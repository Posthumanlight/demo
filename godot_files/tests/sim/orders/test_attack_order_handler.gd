extends GutTest
## Attack orders through the processor (docs/design/attacks-and-damage.md §1).

const Code = OrderResult.Code

var services: BattleServices


func before_each() -> void:
	services = BattleServices.create_default()


func _duel() -> BattleState:
	return BattleBuilder.new().map(["....."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK: 2, StatIds.CRIT_CHANCE: 50}).count(10) \
		.unit(2, Vector2i(1, 0)).with_stats({StatIds.HP: 10}).count(10) \
		.unit(2, Vector2i(4, 0)).with_stats({StatIds.HP: 10}).count(10).build()


func _attack(state: BattleState, unit_id: int, target_id: int) -> OrderResult:
	return services.processor.process(state, AttackOrder.new(unit_id, target_id))


func test_attack_emits_attack_then_damage_events() -> void:
	var state := _duel()
	var r := _attack(state, 1, 2)
	assert_true(r.is_ok(), r.message)
	assert_eq(r.events.size(), 3)
	var attack := r.events[0] as AttackEvent
	assert_not_null(attack)
	assert_eq(attack.attacker_id, 1)
	assert_eq(attack.target_id, 2)
	assert_true(attack.is_melee)
	assert_true(r.events[1] is DamageDealtEvent)
	assert_true(r.events[2] is UnitHealthChangedEvent)
	assert_lt(state.unit(2).health.count, 10)


func test_path_attack_validates_the_path_and_the_target_from_its_end() -> void:
	var state := _duel()  # unit 1 (melee, move 4) at (0,0); unit 3 at (4,0)
	var order := AttackOrder.new(1, 3, [Vector2i(1, 0)])
	assert_eq(services.processor.validate(state, order).code, Code.BLOCKED, "unit 2 stands on (1,0)")
	state = BattleBuilder.new().map(["......", "......"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK: 2}).count(10) \
		.unit(2, Vector2i(4, 0)).with_stats({StatIds.HP: 10}).count(10).build()
	assert_eq(services.processor.validate(state, AttackOrder.new(1, 2, [Vector2i(1, 0)])).code, Code.OUT_OF_RANGE,
		"from (1,0) the target is 3 tiles away")
	assert_eq(state.unit(1).anchor, Vector2i(0, 0), "validation moves nothing")
	var path: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	assert_true(services.processor.validate(state, AttackOrder.new(1, 2, path)).is_ok())


func test_path_attack_costs_the_move_too() -> void:
	var state := _duel()
	var in_place := services.processor.turn_cost(state, AttackOrder.new(1, 2))
	var with_path := services.processor.turn_cost(state, AttackOrder.new(1, 2, [Vector2i(0, 0)]))
	assert_false(in_place.uses_move)
	assert_true(with_path.uses_move)
	assert_true(with_path.uses_action and with_path.ends_turn)


func test_path_attack_resolves_as_move_then_attack() -> void:
	var state := BattleBuilder.new().map(["......"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK: 2}).count(10) \
		.unit(2, Vector2i(4, 0)).with_stats({StatIds.HP: 10}).count(10).build()
	var path: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	var r := services.processor.process(state, AttackOrder.new(1, 2, path))
	assert_true(r.is_ok(), r.message)
	assert_true(r.events[0] is UnitMovedEvent)
	assert_true(r.events[1] is AttackEvent)
	assert_eq(state.unit(1).anchor, Vector2i(3, 0))


func test_handler_apply_refuses_multi_stage_orders() -> void:
	var handler := AttackOrderHandler.new(services.damage, MoveOrderHandler.new(services.rules_factory))
	var state := _duel()
	assert_eq(handler.apply(state, AttackOrder.new(1, 3, [Vector2i(0, 0)])).code, Code.UNSUPPORTED_ORDER)


func test_unknown_attacker() -> void:
	assert_eq(_attack(_duel(), 99, 2).code, Code.UNKNOWN_UNIT)


func test_unknown_target() -> void:
	assert_eq(_attack(_duel(), 1, 99).code, Code.UNKNOWN_TARGET)


func test_out_of_range_target() -> void:
	assert_eq(_attack(_duel(), 1, 3).code, Code.OUT_OF_RANGE)


func test_rejected_order_changes_nothing() -> void:
	var state := _duel()
	var rng_before := state.random.to_dict()
	var r := _attack(state, 1, 3)
	assert_false(r.is_ok())
	assert_eq(r.events.size(), 0)
	assert_eq(state.unit(3).health.count, 10)
	assert_eq(state.random.to_dict(), rng_before)


func test_validate_does_not_resolve() -> void:
	var state := _duel()
	assert_true(services.processor.validate(state, AttackOrder.new(1, 2)).is_ok())
	assert_eq(state.unit(2).health.count, 10)
	assert_eq(state.random.draws, 0)


func test_attacking_a_killed_stack_is_rejected() -> void:
	var state := BattleBuilder.new().map([".."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK: 100}).count(10) \
		.unit(2, Vector2i(1, 0)).count(1).build()
	var first := _attack(state, 1, 2)
	assert_true(first.events.back() is UnitDiedEvent)
	assert_eq(_attack(state, 1, 2).code, Code.UNKNOWN_TARGET)


func test_dead_unit_cannot_attack() -> void:
	var state := BattleBuilder.new().map([".."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK: 100}).count(10) \
		.unit(2, Vector2i(1, 0)).count(1).build()
	_attack(state, 1, 2)
	assert_eq(_attack(state, 2, 1).code, Code.UNKNOWN_UNIT)
