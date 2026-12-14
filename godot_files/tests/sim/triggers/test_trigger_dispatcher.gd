extends GutTest
## The event queue and after-phase triggers (conditions-and-events.md §4.2): roles, conditions, order,
## chains with cause/depth, the chain limit, dead owners, and triggers on turn events.
## Units: 1 (side 1, speed 9, 10 x attack 2), 2 (side 2, speed 5, 5 x hp 50), 3 (side 2, speed 3, hp 50).

var services: BattleServices
var state: BattleState
var fired: Array = []


func before_each() -> void:
	services = BattleServices.create_default()
	fired = []
	state = BattleBuilder.new().map(["......"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK: 2, StatIds.SPEED: 9, StatIds.HP: 50}).count(10) \
		.unit(2, Vector2i(1, 0), 1, 5, UnitDef.MODE_GROUND, [&"infantry"]) \
		.with_stats({StatIds.HP: 50, StatIds.SPEED: 5, StatIds.ATTACK: 1}).count(5) \
		.unit(2, Vector2i(3, 0)).with_stats({StatIds.HP: 50, StatIds.SPEED: 3, StatIds.ATTACK: 1}).build()


func _attack(source_id: int, target_id: int) -> Array[BattleEvent]:
	var source := state.unit(source_id)
	var request := DamageRequest.for_attack(source, state.unit(target_id), BasicAttack.profile_for(source))
	return services.dispatcher.process(state, services.damage.deal(state, request))


func _add(listener: TriggerListener) -> void:
	TriggerFixtures.install(services, state, listener)


func _listen(id: StringName, event_type: StringName, owner_id: int = TriggerRule.NO_OWNER,
		condition: Condition = null) -> void:
	_add(TriggerListener.new(id, event_type, _Record.new(fired, id), owner_id, condition))


func _of_type(events: Array[BattleEvent], type: StringName) -> Array[BattleEvent]:
	var out: Array[BattleEvent] = []
	for e in events:
		if e.event_type() == type:
			out.append(e)
	return out


func test_listener_sees_the_event_roles() -> void:
	_listen(&"on_hit", DamageDealtEvent.TYPE)
	_attack(1, 2)
	assert_eq(fired.size(), 1)
	var seen: Dictionary = fired[0]
	assert_eq(seen["source"], 1)
	assert_eq(seen["target"], 2)
	assert_true(seen["ability_melee"], "the attack's tags are the ability role")
	assert_eq(seen["event"], DamageDealtEvent.TYPE)


func test_condition_filters_listeners() -> void:
	_listen(&"vs_infantry", DamageDealtEvent.TYPE, TriggerRule.NO_OWNER,
		TagCondition.create(ConditionContext.TARGET, TagQuery.create([&"infantry"])))
	_attack(1, 3)
	assert_eq(fired.size(), 0, "unit 3 is not infantry")
	_attack(1, 2)
	assert_eq(fired.size(), 1)


func test_listener_order_follows_the_turn_order() -> void:
	services.engine.start_battle(state)  # round order 1, 2, 3; unit 1 is active
	_listen(&"global_a", DamageDealtEvent.TYPE)
	_listen(&"owned_by_3", DamageDealtEvent.TYPE, 3)
	_listen(&"owned_by_2", DamageDealtEvent.TYPE, 2)
	_listen(&"owned_by_1", DamageDealtEvent.TYPE, 1)
	_listen(&"global_b", DamageDealtEvent.TYPE)
	_attack(1, 3)
	var order := []
	for entry: Dictionary in fired:
		order.append(entry["id"])
	assert_eq(order, [&"owned_by_1", &"owned_by_2", &"owned_by_3", &"global_a", &"global_b"])


func test_triggered_events_carry_cause_and_depth() -> void:
	_add(TriggerListener.new(&"thorns_2", DamageDealtEvent.TYPE, _Thorns.new(), 2))
	var events := _attack(1, 2)
	var hits := _of_type(events, DamageDealtEvent.TYPE)
	assert_eq(hits.size(), 2, "the hit and the reflected hit")
	assert_eq([hits[0].cause, hits[0].depth], [&"", 0])
	assert_eq([hits[1].cause, hits[1].depth], [&"thorns_2", 1])
	assert_eq((hits[1] as DamageDealtEvent).target_id, 1)
	for e in events.slice(events.find(hits[1])):
		assert_eq(e.cause, &"thorns_2", "every event of the reflected hit is attributed")


func test_chain_limit_stops_ping_pong() -> void:
	# Units 1 and 2 both reflect damage: each reflection triggers the other's thorns. The "I was hit"
	# check is a condition, so only the matching listener counts (and is skipped) at the limit.
	_add(TriggerListener.new(&"thorns_1", DamageDealtEvent.TYPE, _Thorns.new(), 1,
		_TargetIsSelf.new()))
	_add(TriggerListener.new(&"thorns_2", DamageDealtEvent.TYPE, _Thorns.new(), 2,
		_TargetIsSelf.new()))
	var events := _attack(1, 2)
	var hits := _of_type(events, DamageDealtEvent.TYPE)
	assert_eq(hits.size(), 1 + TriggerDispatcher.CHAIN_LIMIT)
	assert_eq(hits.back().depth, TriggerDispatcher.CHAIN_LIMIT)
	var skipped := _of_type(events, TriggerSkippedEvent.TYPE)
	assert_eq(skipped.size(), 1)
	assert_eq((skipped[0] as TriggerSkippedEvent).skipped_depth, TriggerDispatcher.CHAIN_LIMIT + 1)


func test_dead_owner_only_reacts_to_its_own_death() -> void:
	_listen(&"watcher_3_hits", DamageDealtEvent.TYPE, 3)
	_listen(&"watcher_3_death", UnitDiedEvent.TYPE, 3)
	var three := state.unit(3)
	var request := DamageRequest.for_attack(state.unit(1), three, BasicAttack.profile_for(state.unit(1)))
	request.percent = 10000  # kill it
	services.dispatcher.process(state, services.damage.deal(state, request))
	assert_null(state.unit(3))
	var ids := []
	for entry: Dictionary in fired:
		ids.append(entry["id"])
	assert_eq(ids, [&"watcher_3_death"], "its on-hit rule no longer fires, its death rule does")
	fired.clear()
	_attack(1, 2)
	assert_eq(fired.size(), 0)


func test_hitting_the_target_again_after_a_kill_reports_one_death() -> void:
	# On every hit, hit the target again: the follow-up hit would land on the corpse once the first one kills.
	_add(TriggerListener.new(&"double_tap", DamageDealtEvent.TYPE, _HitTargetAgain.new()))
	var request := DamageRequest.for_attack(state.unit(1), state.unit(3), BasicAttack.profile_for(state.unit(1)))
	request.percent = 10000  # kill unit 3 outright
	var events := services.dispatcher.process(state, services.damage.deal(state, request))
	assert_null(state.unit(3))
	assert_eq(_of_type(events, UnitDiedEvent.TYPE).size(), 1, "a stack dies exactly once")
	assert_eq(_of_type(events, DamageDealtEvent.TYPE).size(), 1, "the follow-up hit on the corpse does nothing")
	assert_eq(_of_type(events, TriggerSkippedEvent.TYPE).size(), 0)


func test_turn_started_triggers_fire_through_the_engine() -> void:
	_listen(&"on_turn", TurnStartedEvent.TYPE)
	services.engine.start_battle(state)
	assert_eq(fired.size(), 1)
	assert_eq(fired[0]["source"], 1, "the actor is the source role")
	services.engine.submit(state, EndTurnOrder.new(1))
	assert_eq(fired.size(), 2)
	assert_eq(fired[1]["source"], 2)


## A commander-owned rule is live while its side is in the battle, and the commander's turn events resolve
## to the commander (self and source), not to a unit or corpse.
func test_commander_turn_events_resolve_the_commander() -> void:
	state = BattleBuilder.new().map(["......"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(3, 0)).with_stats({StatIds.SPEED: 5}) \
		.commander(1, {CommanderStatIds.SPEED: 20}).build()
	var cid := state.commander_of(1).id
	_listen(&"commander_turn", TurnStartedEvent.TYPE, cid, _SourceIsSelf.new())
	services.engine.start_battle(state)
	assert_eq(state.turns.active_id(), cid)
	assert_eq(fired.size(), 1, "fires on the commander's own turn")
	assert_eq(fired[0]["source"], cid)
	assert_eq(fired[0]["self"], cid)
	assert_true(fired[0]["source_is_commander"])
	assert_true(services.engine.submit(state, EndTurnOrder.new(cid)).is_ok())
	assert_eq(state.turns.active_id(), 1)
	assert_eq(fired.size(), 1, "unit 1's turn: the source is not the commander")


## Once its side has no living unit the commander has left the battle, and its rule stops firing.
func test_commander_rule_stops_firing_after_its_side_is_wiped() -> void:
	state = BattleBuilder.new().map(["......"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(3, 0)).with_stats({StatIds.SPEED: 5}) \
		.unit(3, Vector2i(5, 0)).with_stats({StatIds.SPEED: 3}) \
		.commander(1, {CommanderStatIds.SPEED: 20}).build()
	var cid := state.commander_of(1).id
	_listen(&"commander_any_turn", TurnStartedEvent.TYPE, cid)
	services.engine.start_battle(state)
	assert_eq(state.turns.active_id(), cid)
	assert_eq(fired.size(), 1, "live while its side is in the battle")
	var unit := state.unit(1)
	unit.health.take_damage(1000000, unit.stats.value(StatIds.HP))
	state.kill_unit(unit)
	services.dispatcher.process(state, services.turns.after_action(state))  # the departed commander's turn ends
	assert_eq(state.turns.active_id(), 2)
	assert_eq(fired.size(), 1, "side 1 is wiped: the commander's rule no longer fires on unit 2's turn")


func test_triggers_replay_deterministically() -> void:
	var first := _replay()
	var second := _replay()
	assert_eq(first, second)
	assert_gt(first.size(), 3)


func _replay() -> Array:
	var s := BattleServices.create_default()
	var st := BattleBuilder.new().with_seed(99).map(["......"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK: 2, StatIds.SPEED: 9, StatIds.HP: 50, StatIds.CRIT_CHANCE: 50}).count(10) \
		.unit(2, Vector2i(1, 0)).with_stats({StatIds.HP: 50, StatIds.SPEED: 5, StatIds.ATTACK: 1, StatIds.CRIT_CHANCE: 50}).count(5).build()
	TriggerFixtures.install(s, st, TriggerListener.new(&"thorns_2", DamageDealtEvent.TYPE, _Thorns.new(), 2))
	var out := []
	for e in s.engine.start_battle(st):
		out.append(e.to_dict())
	for order: BattleOrder in [AttackOrder.new(1, 2), AttackOrder.new(2, 1), AttackOrder.new(1, 2)]:
		var r := s.engine.submit(st, order)
		assert_true(r.is_ok(), r.message)
		for e in r.events:
			out.append(e.to_dict())
	return out


## Records the roles it saw.
class _Record:
	extends TriggerAction

	var sink: Array
	var id: StringName

	func _init(p_sink: Array, p_id: StringName) -> void:
		sink = p_sink
		id = p_id

	func run(_state: BattleState, context: ConditionContext, _services: TriggerServices) -> Array[BattleEvent]:
		var source: BattleActor = context.source
		var target: BattleActor = context.target
		var holder: BattleActor = context.self_holder
		sink.append({
			"id": id,
			"self": holder.id if holder != null else 0,
			"source": source.id if source != null else 0,
			"source_is_commander": source != null and source.is_commander(),
			"target": target.id if target != null else 0,
			"ability_melee": context.ability.has_tag(CombatTags.MELEE),
			"event": (context.event as BattleEvent).event_type(),
		})
		return []


## Stand-in for the future `relation(target, self, same_unit)` condition.
class _TargetIsSelf:
	extends Condition

	func is_met(context: ConditionContext) -> bool:
		return context.self_holder != null and context.target == context.self_holder


## Stand-in for the future `relation(source, self, same_unit)` condition.
class _SourceIsSelf:
	extends Condition

	func is_met(context: ConditionContext) -> bool:
		return context.self_holder != null and context.source == context.self_holder


## Deals the source's attack to the event's target again (even if that target just died).
class _HitTargetAgain:
	extends TriggerAction

	func run(state: BattleState, context: ConditionContext, services: TriggerServices) -> Array[BattleEvent]:
		var source: BattleUnit = context.source
		var target: BattleUnit = context.target
		if source == null or target == null:
			return []
		return services.damage.deal(state, DamageRequest.new(source, target))


## When its owner is hit, deals its owner's attack back to the attacker.
class _Thorns:
	extends TriggerAction

	func run(state: BattleState, context: ConditionContext, services: TriggerServices) -> Array[BattleEvent]:
		var owner: BattleUnit = context.self_holder
		var attacker: BattleUnit = context.source
		if owner == null or context.target != owner or attacker == null or state.unit(attacker.id) == null:
			return []
		return services.damage.deal(state, DamageRequest.new(owner, attacker))
