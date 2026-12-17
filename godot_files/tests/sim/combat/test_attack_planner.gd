extends GutTest
## Planning "move there, then attack" (used by the sandbox's tap-to-attack, later by the AI).

const Code = OrderResult.Code

var services: BattleServices


func before_each() -> void:
	services = BattleServices.create_default()


func _plan(state: BattleState, target_id := 2) -> AttackPlanner.Plan:
	return AttackPlanner.plan(state, services.pathfinder, state.unit(1), state.unit(target_id))


func test_adjacent_melee_attacks_in_place() -> void:
	var state := BattleBuilder.new().map(["..."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(1, 0)).build()
	var p := _plan(state)
	assert_true(p.ok, p.message)
	assert_eq(p.path, [])
	assert_eq(p.anchor, Vector2i(0, 0), "attacks from where it stands")
	var order := p.order(1, 2)
	assert_false(order.has_path())
	assert_eq([order.unit_id, order.target_id], [1, 2])


func test_melee_walks_to_the_cheapest_adjacent_stop() -> void:
	var state := BattleBuilder.new().map(["......", "......", "......"]) \
		.unit(1, Vector2i(0, 1), 1, 5).unit(2, Vector2i(5, 1)).build()
	var p := _plan(state)
	assert_true(p.ok, p.message)
	assert_eq(p.path.back(), Vector2i(4, 1))
	assert_eq(p.path.size(), 4)
	assert_eq(p.anchor, Vector2i(4, 1))
	assert_eq(p.order(1, 2).path, p.path, "one order carries the whole plan")
	assert_true(services.processor.validate(state, p.order(1, 2)).is_ok(), "the plan is a legal order")


func test_equal_cost_stops_break_ties_in_row_major_order() -> void:
	# The wall column forces a detour; (1,3) and (3,3) both cost 8. Row-major order picks (1,3).
	var rows := [".....", "..W..", "..W..", "..W..", "....."]
	var state := BattleBuilder.new().map(rows).unit(1, Vector2i(2, 0), 1, 6).unit(2, Vector2i(2, 4)).build()
	var p := _plan(state)
	assert_true(p.ok, p.message)
	assert_eq(p.path.back(), Vector2i(1, 3))


func test_ranged_moves_to_gain_line_of_sight() -> void:
	# The enemy at (2,0) blocks the shot; (1,0) and (0,1) are cheaper but still blocked, (1,1) is clear.
	var state := BattleBuilder.new().map([".....", "....."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK_RANGE: 4}) \
		.unit(2, Vector2i(4, 0)).unit(2, Vector2i(2, 0)).build()
	var p := _plan(state)
	assert_true(p.ok, p.message)
	assert_eq(p.path, [Vector2i(1, 1)])


func test_ranged_steps_out_of_forest_to_shoot() -> void:
	# Fully in forest the shooter is blind; the cheapest stop outside the forest is (1,0).
	var state := BattleBuilder.new().map(["^....", "^...."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK_RANGE: 4}).unit(2, Vector2i(4, 0)).build()
	var p := _plan(state)
	assert_true(p.ok, p.message)
	assert_eq(p.path, [Vector2i(1, 0)])


func test_planner_does_not_choose_a_fully_forested_anchor() -> void:
	# The enemy at (2,0) blocks; (1,1), the cheapest clear stop without forest, is forest here.
	var state := BattleBuilder.new().map([".....", ".^..."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK_RANGE: 4}) \
		.unit(2, Vector2i(4, 0)).unit(2, Vector2i(2, 0)).build()
	var p := _plan(state)
	assert_true(p.ok, p.message)
	assert_ne(p.anchor, Vector2i(1, 1))
	assert_false(state.grid.conceals(p.anchor))
	assert_true(services.processor.validate(state, p.order(1, 2)).is_ok(), "the plan is a legal order")


func test_unreachable_target_fails() -> void:
	var state := BattleBuilder.new().map(["......"]).unit(1, Vector2i(0, 0), 1, 1).unit(2, Vector2i(5, 0)).build()
	var p := _plan(state)
	assert_false(p.ok)
	assert_eq(p.code, Code.OUT_OF_RANGE)


func test_ally_is_not_planned() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(1, Vector2i(3, 0)).build()
	var p := _plan(state)
	assert_false(p.ok)
	assert_eq(p.code, Code.NOT_HOSTILE)


func test_plan_can_be_submitted_as_move_then_attack() -> void:
	var state := BattleBuilder.new().map(["......"]).unit(1, Vector2i(0, 0), 1, 5).unit(2, Vector2i(5, 0)).build()
	var p := _plan(state)
	assert_true(p.ok, p.message)
	assert_true(services.processor.process(state, MoveOrder.new(1, p.path)).is_ok())
	assert_true(services.processor.process(state, AttackOrder.new(1, 2)).is_ok())


func test_without_moving_only_attacks_in_place() -> void:
	var state := BattleBuilder.new().map(["......"]).unit(1, Vector2i(0, 0), 1, 5).unit(2, Vector2i(3, 0)).build()
	var stuck := AttackPlanner.plan(state, services.pathfinder, state.unit(1), state.unit(2), false)
	assert_false(stuck.ok)
	assert_eq(stuck.code, Code.OUT_OF_RANGE)
	assert_true(AttackPlanner.plan(state, services.pathfinder, state.unit(1), state.unit(2), true).ok)