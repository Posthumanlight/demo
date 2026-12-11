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


func _listen(id: StringName, event_type: StringName, owner_id: int = TriggerRule.NO_OWNER,
		condition: Condition = null) -> void:
	services.code_triggers.add_listener(TriggerListener.new(id, event_type, _Record.new(fired, id), owner_id, condition))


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
	services.code_triggers.add_listener(TriggerListener.new(&"thorns_2", DamageDealtEvent.TYPE, _Thorns.new(), 2))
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
	services.code_triggers.add_listener(TriggerListener.new(&"thorns_1", DamageDealtEvent.TYPE, _Thorns.new(), 1,
		_TargetIsSelf.new()))
	services.code_triggers.add_listener(TriggerListener.new(&"thorns_2", DamageDealtEvent.TYPE, _Thorns.new(), 2,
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


func test_turn_started_triggers_fire_through_the_engine() -> void:
	_listen(&"on_turn", TurnStartedEvent.TYPE)
	services.engine.start_battle(state)
	assert_eq(fired.size(), 1)
	assert_eq(fired[0]["source"], 1, "the actor is the source role")
	services.engine.submit(state, EndTurnOrder.new(1))
	assert_eq(fired.size(), 2)
	assert_eq(fired[1]["source"], 2)


func test_triggers_replay_deterministically() -> void:
	var first := _replay()
	var second := _replay()
	assert_eq(first, second)
	assert_gt(first.size(), 3)


func _replay() -> Array:
	var s := BattleServices.create_default()
	s.code_triggers.add_listener(TriggerListener.new(&"thorns_2", DamageDealtEvent.TYPE, _Thorns.new(), 2))
	var st := BattleBuilder.new().with_seed(99).map(["......"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK: 2, StatIds.SPEED: 9, StatIds.HP: 50, StatIds.CRIT_CHANCE: 50}).count(10) \
		.unit(2, Vector2i(1, 0)).with_stats({StatIds.HP: 50, StatIds.SPEED: 5, StatIds.ATTACK: 1, StatIds.CRIT_CHANCE: 50}).count(5).build()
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
		var source: BattleUnit = context.source
		var target: BattleUnit = context.target
		sink.append({
			"id": id,
			"source": source.id if source != null else 0,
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


## When its owner is hit, deals its owner's attack back to the attacker.
class _Thorns:
	extends TriggerAction

	func run(state: BattleState, context: ConditionContext, services: TriggerServices) -> Array[BattleEvent]:
		var owner: BattleUnit = context.self_holder
		var attacker: BattleUnit = context.source
		if owner == null or context.target != owner or attacker == null or state.unit(attacker.id) == null:
			return []
		return services.damage.deal(state, DamageRequest.new(owner, attacker))
