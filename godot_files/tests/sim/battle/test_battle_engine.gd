extends GutTest
## Orders through the engine: turn guard, turn costs, end of turn and battle end
## (turn-order-and-actions.md §3, objectives-and-victory.md §1).
##   0 1 2 3 4 5
##   A . . . E .     A: unit 1, side 1, speed 9, melee attack 50, move 5
##   . . . . . F     E: unit 2, side 2, speed 5, 1 creature (dies in one hit)
##                   F: unit 3, side 2, speed 3

const Code = OrderResult.Code

var services: BattleServices
var state: BattleState


func before_each() -> void:
	services = BattleServices.create_default()
	state = BattleBuilder.new().map(["......", "......"]) \
		.unit(1, Vector2i(0, 0), 1, 5).with_stats({StatIds.SPEED: 9, StatIds.ATTACK: 50}).count(10) \
		.unit(2, Vector2i(4, 0)).with_stats({StatIds.SPEED: 5}).count(1) \
		.unit(2, Vector2i(5, 1)).with_stats({StatIds.SPEED: 3, StatIds.HP: 1000}).count(1).build()


func _submit(order: BattleOrder) -> OrderResult:
	return services.engine.submit(state, order)


func _types(events: Array[BattleEvent]) -> Array[StringName]:
	var out: Array[StringName] = []
	for e in events:
		out.append(e.event_type())
	return out


func test_orders_before_the_battle_starts_are_rejected() -> void:
	assert_eq(_submit(EndTurnOrder.new(1)).code, Code.BATTLE_NOT_STARTED)


func test_start_battle_only_once() -> void:
	assert_gt(services.engine.start_battle(state).size(), 0)
	assert_eq(services.engine.start_battle(state).size(), 0)


func test_only_the_active_unit_may_act() -> void:
	services.engine.start_battle(state)
	assert_eq(_submit(MoveOrder.new(2, [Vector2i(3, 0)])).code, Code.NOT_ACTIVE_UNIT)
	assert_eq(_submit(EndTurnOrder.new(3)).code, Code.NOT_ACTIVE_UNIT)


func test_one_move_per_turn() -> void:
	services.engine.start_battle(state)
	assert_true(_submit(MoveOrder.new(1, [Vector2i(1, 1)])).is_ok())
	var second := _submit(MoveOrder.new(1, [Vector2i(2, 1)]))
	assert_eq(second.code, Code.MOVE_USED)
	assert_eq(state.unit(1).anchor, Vector2i(1, 1))


func test_move_then_attack_ends_the_turn() -> void:
	services.engine.start_battle(state)
	var moved := _submit(MoveOrder.new(1, [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]))
	assert_true(moved.is_ok(), moved.message)
	assert_eq(_types(moved.events), [UnitMovedEvent.TYPE], "a move alone doesn't end the turn")
	var attack := _submit(AttackOrder.new(1, 2))
	assert_true(attack.is_ok(), attack.message)
	var types := _types(attack.events)
	assert_eq(types.slice(0, 2), [AttackEvent.TYPE, DamageDealtEvent.TYPE])
	assert_true(types.has(UnitDiedEvent.TYPE))
	assert_eq(types.slice(-2), [TurnEndedEvent.TYPE, TurnStartedEvent.TYPE])
	assert_eq(state.turns.active_id(), 3, "unit 2 died, so unit 3 acts next")


func test_attack_before_moving_still_ends_the_turn() -> void:
	state = BattleBuilder.new().map(["......", "......"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(1, 0)).with_stats({StatIds.SPEED: 5, StatIds.HP: 1000}).build()
	services.engine.start_battle(state)
	assert_true(_submit(AttackOrder.new(1, 2)).is_ok())
	assert_eq(state.turns.active_id(), 2)
	assert_eq(_submit(MoveOrder.new(1, [Vector2i(0, 1)])).code, Code.NOT_ACTIVE_UNIT)


func test_end_turn_passes_to_the_next_unit() -> void:
	services.engine.start_battle(state)
	var r := _submit(EndTurnOrder.new(1))
	assert_true(r.is_ok(), r.message)
	assert_eq(_types(r.events), [TurnEndedEvent.TYPE, TurnStartedEvent.TYPE])
	assert_eq(state.turns.active_id(), 2)


func test_handler_rules_still_apply() -> void:
	services.engine.start_battle(state)
	assert_eq(_submit(AttackOrder.new(1, 2)).code, Code.OUT_OF_RANGE)
	assert_true(state.turns.can_act(), "a rejected attack costs nothing")


func test_killing_the_last_enemy_ends_the_battle() -> void:
	state = BattleBuilder.new().map(["......"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9, StatIds.ATTACK: 100}).count(10) \
		.unit(2, Vector2i(1, 0)).with_stats({StatIds.SPEED: 5}).count(1).build()
	services.engine.start_battle(state)
	var r := _submit(AttackOrder.new(1, 2))
	assert_true(r.is_ok(), r.message)
	assert_eq(_types(r.events).back(), BattleEndedEvent.TYPE)
	assert_false(_types(r.events).has(TurnEndedEvent.TYPE), "no turn flow after the battle is decided")
	assert_true(state.is_over())
	assert_eq(state.outcome.winner_sides, PackedInt32Array([1]))
	assert_eq(_submit(EndTurnOrder.new(1)).code, Code.BATTLE_OVER)


func test_rejected_orders_change_nothing() -> void:
	services.engine.start_battle(state)
	var rng_before := state.random.to_dict()
	assert_false(_submit(AttackOrder.new(1, 2)).is_ok())
	assert_false(_submit(MoveOrder.new(1, [Vector2i(3, 0)])).is_ok(), "not adjacent")
	assert_eq(state.turns.active_id(), 1)
	assert_true(state.turns.can_move())
	assert_true(state.turns.can_act())
	assert_eq(state.unit(1).anchor, Vector2i(0, 0))
	assert_eq(state.random.to_dict(), rng_before)


## Unit 1 (side 1, speed 9, melee attack 50, move 5) at (0, 0); unit 2 (side 1, speed 1) at (0, 1);
## unit 3 (side 2, speed 5, 1000 HP, attack 10) at (4, 0), owner of the traps. Round order: 1, 3, 2.
func _trap_battle() -> BattleState:
	return BattleBuilder.new().map(["......", "......"]) \
		.unit(1, Vector2i(0, 0), 1, 5).with_stats({StatIds.SPEED: 9, StatIds.ATTACK: 50}).count(10) \
		.unit(1, Vector2i(0, 1)).with_stats({StatIds.SPEED: 1}) \
		.unit(2, Vector2i(4, 0)).with_stats({StatIds.SPEED: 5, StatIds.HP: 1000, StatIds.ATTACK: 10}).build()


## A trap owned by unit 3: on `event_type`, kills the event's unit if it is hostile to the owner.
func _trap(event_type: StringName) -> void:
	TriggerFixtures.install(services, state,
		TriggerListener.new(StringName("trap_" + event_type), event_type, _Kill.new(), 3, _HostileToOwner.new()))


func _of_type(events: Array[BattleEvent], type: StringName) -> Array[BattleEvent]:
	return events.filter(func(e: BattleEvent) -> bool: return e.event_type() == type)


func test_a_mine_killing_the_mover_passes_the_turn() -> void:
	state = _trap_battle()
	_trap(UnitMovedEvent.TYPE)
	services.engine.start_battle(state)
	var r := _submit(MoveOrder.new(1, [Vector2i(1, 0)]))
	assert_true(r.is_ok(), r.message)
	assert_null(state.unit(1), "the mine killed the mover")
	var ended := _of_type(r.events, TurnEndedEvent.TYPE)
	assert_eq(ended.size(), 1)
	assert_eq((ended[0] as TurnEndedEvent).actor_id, 1, "the dead unit's turn ends")
	assert_eq(state.turns.active_id(), 3)
	assert_true(_submit(EndTurnOrder.new(3)).is_ok(), "the battle goes on")
	assert_eq(state.turns.active_id(), 2)


func test_a_turn_started_trap_passes_the_turn_and_can_end_the_battle() -> void:
	state = _trap_battle()
	_trap(TurnStartedEvent.TYPE)
	var opening := services.engine.start_battle(state)
	assert_null(state.unit(1), "killed as its turn started")
	assert_eq(_of_type(opening, TurnEndedEvent.TYPE).size(), 1)
	assert_eq(state.turns.active_id(), 3, "the turn moved on")
	var r := _submit(EndTurnOrder.new(3))  # unit 2's turn starts: the trap kills side 1's last unit
	assert_true(r.is_ok(), r.message)
	assert_null(state.unit(2))
	assert_true(state.is_over(), "victory is re-checked after turn_started triggers")
	assert_eq(_types(r.events).slice(-2), [TurnEndedEvent.TYPE, BattleEndedEvent.TYPE],
		"the dead unit's turn ends, then the battle is decided (§4.1)")
	assert_eq(state.outcome.winner_sides, PackedInt32Array([2]))


func test_after_action_is_idempotent() -> void:
	services.engine.start_battle(state)
	assert_eq(services.turns.after_action(state).size(), 0, "nothing due on a fresh turn")
	_submit(MoveOrder.new(1, [Vector2i(1, 0)]))
	assert_eq(services.turns.after_action(state).size(), 0)


func test_move_then_attack_is_one_order() -> void:
	services.engine.start_battle(state)
	var r := _submit(AttackOrder.new(1, 2, [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]))
	assert_true(r.is_ok(), r.message)
	assert_eq(_types(r.events).slice(0, 3), [UnitMovedEvent.TYPE, AttackEvent.TYPE, DamageDealtEvent.TYPE])
	assert_eq(state.unit(1).anchor, Vector2i(3, 0))
	assert_null(state.unit(2))
	assert_eq(state.turns.active_id(), 3, "the attack ended the turn")


func test_a_rejected_move_then_attack_moves_nothing() -> void:
	services.engine.start_battle(state)
	var out_of_range := _submit(AttackOrder.new(1, 3, [Vector2i(1, 0)]))
	assert_eq(out_of_range.code, Code.OUT_OF_RANGE, "unit 3 is out of reach from the path's end")
	var bad_path := _submit(AttackOrder.new(1, 2, [Vector2i(2, 0)]))
	assert_eq(bad_path.code, Code.NOT_ADJACENT)
	assert_eq(state.unit(1).anchor, Vector2i(0, 0))
	assert_true(state.turns.can_move())
	assert_true(state.turns.can_act())


func test_move_then_attack_needs_the_move() -> void:
	services.engine.start_battle(state)
	assert_true(_submit(MoveOrder.new(1, [Vector2i(1, 0)])).is_ok())
	var r := _submit(AttackOrder.new(1, 2, [Vector2i(2, 0), Vector2i(3, 0)]))
	assert_eq(r.code, Code.MOVE_USED)
	assert_eq(state.unit(1).anchor, Vector2i(1, 0))


func test_a_mine_on_the_path_interrupts_the_attack_and_ends_the_turn() -> void:
	state = _trap_battle()
	_trap(UnitMovedEvent.TYPE)
	services.engine.start_battle(state)
	var r := _submit(AttackOrder.new(1, 3, [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]))
	assert_true(r.is_ok(), "accepted: the order was legal when submitted")
	var interrupted := _of_type(r.events, OrderInterruptedEvent.TYPE)
	assert_eq(interrupted.size(), 1)
	var why := interrupted[0] as OrderInterruptedEvent
	assert_eq([why.unit_id, why.stage_type, why.code], [1, AttackOrder.TYPE, Code.UNKNOWN_UNIT])
	assert_false(_types(r.events).has(AttackEvent.TYPE), "no attack was made")
	assert_eq(state.unit(3).health.top_hp, 1000)
	assert_eq(state.turns.active_id(), 3)


## Unit 1 (side 1, speed 5, melee attack 50, 1 creature) at (0, 0); unit 2 (side 2, speed 3, 1000 HP,
## attack 10) at (1, 0), next to it; commander 3 (side 1, speed 7). Round order: 3, 1, 2.
func _commander_battle() -> BattleState:
	return BattleBuilder.new().map(["......", "......"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 5, StatIds.ATTACK: 50}).count(1) \
		.unit(2, Vector2i(1, 0)).with_stats({StatIds.SPEED: 3, StatIds.HP: 1000, StatIds.ATTACK: 10}) \
		.commander(1, {CommanderStatIds.SPEED: 7}).build()


func test_commander_takes_a_turn_and_ends_it() -> void:
	state = _commander_battle()
	var cid := state.commander_of(1).id
	var opening := services.engine.start_battle(state)
	assert_eq(state.turns.active_id(), cid, "the fastest actor is the commander")
	assert_eq((_of_type(opening, TurnStartedEvent.TYPE)[0] as TurnStartedEvent).actor_id, cid)
	assert_eq(services.turns.after_action(state).size(), 0, "a commander's turn doesn't end by itself")
	assert_eq(_submit(MoveOrder.new(cid, [Vector2i(0, 1)])).code, Code.UNKNOWN_UNIT, "a commander can't move")
	assert_eq(_submit(AttackOrder.new(cid, 2)).code, Code.UNKNOWN_UNIT, "a commander can't attack")
	assert_eq(state.turns.active_id(), cid)
	var r := _submit(EndTurnOrder.new(cid))
	assert_true(r.is_ok(), r.message)
	assert_eq(_types(r.events), [TurnEndedEvent.TYPE, TurnStartedEvent.TYPE])
	assert_eq((r.events[0] as TurnEndedEvent).actor_id, cid)
	assert_eq(state.turns.active_id(), 1)
	assert_eq(_submit(EndTurnOrder.new(cid)).code, Code.NOT_ACTIVE_UNIT)


func test_wiping_the_side_during_the_commanders_turn_ends_it() -> void:
	state = _commander_battle()
	var cid := state.commander_of(1).id
	# Owned by unit 2: when a hostile commander's turn starts, kills every unit of the commander's side.
	TriggerFixtures.install(services, state,
		TriggerListener.new(&"wipe_side", TurnStartedEvent.TYPE, _KillCommandersSide.new(), 2))
	var opening := services.engine.start_battle(state)
	assert_null(state.unit(1), "side 1's last unit died on the commander's turn")
	assert_null(state.actor(cid), "the commander left the battle with its side")
	var types := _types(opening)
	var ended := _of_type(opening, TurnEndedEvent.TYPE)
	assert_eq(ended.size(), 1)
	assert_eq((ended[0] as TurnEndedEvent).actor_id, cid, "the commander's turn ends at once")
	assert_eq(types.slice(-2), [TurnEndedEvent.TYPE, BattleEndedEvent.TYPE], "then the battle is decided")
	assert_true(state.is_over())
	assert_eq(state.outcome.winner_sides, PackedInt32Array([2]))


func test_validate_does_not_change_state() -> void:
	services.engine.start_battle(state)
	assert_true(services.engine.validate(state, MoveOrder.new(1, [Vector2i(1, 0)])).is_ok())
	assert_eq(state.unit(1).anchor, Vector2i(0, 0))
	assert_true(state.turns.can_move())


## Kills the event's unit (source role), dealt by the trap's owner.
class _Kill:
	extends TriggerAction

	func run(state: BattleState, context: ConditionContext, services: TriggerServices) -> Array[BattleEvent]:
		var request := DamageRequest.new(context.self_holder, context.source)
		request.percent = 1_000_000
		request.ignores_defence = true
		return services.damage.deal(state, request)


## If the event's actor is a commander hostile to the rule's owner, kills every living unit of its side.
class _KillCommandersSide:
	extends TriggerAction

	func run(state: BattleState, context: ConditionContext, services: TriggerServices) -> Array[BattleEvent]:
		var owner: BattleUnit = context.self_holder
		var actor: BattleActor = context.source
		if owner == null or actor == null or not actor.is_commander() \
				or not state.relations.is_hostile(owner.side, actor.side):
			return []
		var events: Array[BattleEvent] = []
		for unit in state.sorted_units():
			if unit.side == actor.side:
				var request := DamageRequest.new(owner, unit)
				request.percent = 1_000_000
				request.ignores_defence = true
				events.append_array(services.damage.deal(state, request))
		return events


## The event's unit is alive and hostile to the rule's owner.
class _HostileToOwner:
	extends Condition

	func is_met(context: ConditionContext) -> bool:
		var owner: BattleUnit = context.self_holder
		var unit: BattleUnit = context.source
		var battle := context.state as BattleState
		return owner != null and unit != null and battle.unit(unit.id) != null \
			and battle.relations.is_hostile(owner.side, unit.side)
