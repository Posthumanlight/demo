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


func test_validate_does_not_change_state() -> void:
	services.engine.start_battle(state)
	assert_true(services.engine.validate(state, MoveOrder.new(1, [Vector2i(1, 0)])).is_ok())
	assert_eq(state.unit(1).anchor, Vector2i(0, 0))
	assert_true(state.turns.can_move())
