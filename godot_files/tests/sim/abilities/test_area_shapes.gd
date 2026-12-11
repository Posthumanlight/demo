extends GutTest
## Area shapes (docs/design/abilities.md §5.1): exact cells, in their fixed order.


func _cells(shape: AreaShape, state: BattleState, user: BattleActor, aimed: Vector2i) -> Array[Vector2i]:
	return shape.cells(state, user, aimed)


func test_single_is_the_aimed_cell() -> void:
	var state := BattleBuilder.new().map(["....", "...."]).unit(1, Vector2i(0, 0)).build()
	assert_eq(_cells(SingleShape.new(), state, state.unit(1), Vector2i(2, 1)), [Vector2i(2, 1)] as Array[Vector2i])


func test_single_off_the_map_is_empty() -> void:
	var state := BattleBuilder.new().map(["....", "...."]).unit(1, Vector2i(0, 0)).build()
	assert_eq(_cells(SingleShape.new(), state, state.unit(1), Vector2i(9, 1)).size(), 0)


func test_square_2_top_left_is_the_aimed_cell() -> void:
	var state := BattleBuilder.new().map(["......", "......", "......", "......"]).unit(1, Vector2i(0, 0)).build()
	var expected: Array[Vector2i] = [Vector2i(3, 1), Vector2i(4, 1), Vector2i(3, 2), Vector2i(4, 2)]
	assert_eq(_cells(AbilityFixtures.square(2), state, state.unit(1), Vector2i(3, 1)), expected)


func test_square_drops_cells_off_the_map() -> void:
	var state := BattleBuilder.new().map(["......", "......", "......", "......"]).unit(1, Vector2i(0, 0)).build()
	assert_eq(_cells(AbilityFixtures.square(2), state, state.unit(1), Vector2i(5, 3)), [Vector2i(5, 3)] as Array[Vector2i])


func test_square_origin_is_the_aimed_cell() -> void:
	var state := BattleBuilder.new().map(["......", "......"]).unit(1, Vector2i(0, 0)).build()
	assert_eq(AbilityFixtures.square(2).origin(state, state.unit(1), Vector2i(3, 1)), Vector2i(3, 1))


func test_line_from_a_1x1_user() -> void:
	var state := BattleBuilder.new().map(["........", "........", "........", "........"]) \
		.unit(1, Vector2i(0, 2)).build()
	var expected: Array[Vector2i] = []
	for x in range(1, 7):
		expected.append(Vector2i(x, 2))
	assert_eq(_cells(AbilityFixtures.line(6), state, state.unit(1), Vector2i(2, 2)), expected)


func test_line_from_a_2x2_user_starts_from_its_nearest_footprint_cell() -> void:
	var rows: Array[String] = []
	for y in 9:
		rows.append(".........")
	var state := BattleBuilder.new().map(rows).unit(1, Vector2i(0, 0), 2).build()
	var line := AbilityFixtures.line(6)
	assert_eq(line.origin(state, state.unit(1), Vector2i(5, 5)), Vector2i(1, 1))
	var expected: Array[Vector2i] = []
	for i in range(2, 8):
		expected.append(Vector2i(i, i))
	assert_eq(_cells(line, state, state.unit(1), Vector2i(5, 5)), expected)


func test_line_origin_for_an_orthogonal_aim_from_a_2x2_user() -> void:
	var state := BattleBuilder.new().map(["........", "........", "........"]).unit(1, Vector2i(0, 1), 2).build()
	var line := AbilityFixtures.line(3)
	assert_eq(line.origin(state, state.unit(1), Vector2i(5, 1)), Vector2i(1, 1))
	var expected: Array[Vector2i] = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)]
	assert_eq(_cells(line, state, state.unit(1), Vector2i(5, 1)), expected)


func test_line_is_stopped_before_a_high_wall() -> void:
	var state := BattleBuilder.new().map(["........", "........", "...W....", "........"]) \
		.unit(1, Vector2i(0, 2)).build()
	var expected: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 2)]
	assert_eq(_cells(AbilityFixtures.line(6), state, state.unit(1), Vector2i(2, 2)), expected)


func test_low_wall_does_not_stop_a_taller_user() -> void:
	# Same per-cell rule as line of sight: a low wall (height 1) is below a 2x2 user's height 2.
	var state := BattleBuilder.new().map(["........", "...w....", "........"]).unit(1, Vector2i(0, 1), 2).build()
	var expected: Array[Vector2i] = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(5, 1)]
	assert_eq(_cells(AbilityFixtures.line(4), state, state.unit(1), Vector2i(5, 1)), expected)


func test_low_wall_stops_a_1x1_user() -> void:
	var state := BattleBuilder.new().map(["..w....."]).unit(1, Vector2i(0, 0)).build()
	assert_eq(_cells(AbilityFixtures.line(4), state, state.unit(1), Vector2i(5, 0)), [Vector2i(1, 0)] as Array[Vector2i])


func test_line_stops_at_the_edge_of_the_map() -> void:
	var state := BattleBuilder.new().map([".....", ".....", ".....", "....."]).unit(1, Vector2i(0, 2)).build()
	var expected: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2)]
	assert_eq(_cells(AbilityFixtures.line(6), state, state.unit(1), Vector2i(2, 2)), expected)


func test_line_through_a_corner_blocked_on_both_sides_stops() -> void:
	var state := BattleBuilder.new().map([".W..", "W...", "....", "...."]).unit(1, Vector2i(0, 0)).build()
	assert_eq(_cells(AbilityFixtures.line(3), state, state.unit(1), Vector2i(3, 3)).size(), 0)


func test_line_through_a_corner_blocked_on_one_side_passes() -> void:
	var state := BattleBuilder.new().map([".W..", "....", "....", "...."]).unit(1, Vector2i(0, 0)).build()
	var expected: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 3)]
	assert_eq(_cells(AbilityFixtures.line(3), state, state.unit(1), Vector2i(3, 3)), expected)


func test_line_is_not_stopped_by_units() -> void:
	var state := BattleBuilder.new().map(["......"]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(2, 0)) \
		.unit(1, Vector2i(3, 0)).build()
	var expected: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]
	assert_eq(_cells(AbilityFixtures.line(4), state, state.unit(1), Vector2i(1, 0)), expected)


func test_line_aimed_at_a_distant_cell_off_axis() -> void:
	# The trace continues past the aimed cell along the same direction.
	var state := BattleBuilder.new().map(["......", "......", "......"]).unit(1, Vector2i(0, 0)).build()
	var expected: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]
	assert_eq(_cells(AbilityFixtures.line(4), state, state.unit(1), Vector2i(4, 2)).slice(0, 4), expected)


func test_line_rejects_an_aim_inside_the_users_footprint() -> void:
	var state := BattleBuilder.new().map(["....", "...."]).unit(1, Vector2i(0, 0), 2).build()
	var line := AbilityFixtures.line(3)
	assert_eq(line.check_target(state, state.unit(1), Vector2i(1, 1)).code, OrderResult.Code.INVALID_TARGET)
	assert_true(line.check_target(state, state.unit(1), Vector2i(2, 1)).is_ok())


func test_line_needs_a_unit_user() -> void:
	var state := BattleBuilder.new().map(["....", "...."]).unit(1, Vector2i(0, 0)).commander(1).build()
	var line := AbilityFixtures.line(3)
	var commander := state.commander_of(1)
	assert_eq(line.check_target(state, commander, Vector2i(2, 1)).code, OrderResult.Code.INVALID_TARGET)
	assert_eq(_cells(line, state, commander, Vector2i(2, 1)).size(), 0)
