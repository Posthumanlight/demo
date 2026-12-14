extends GutTest
## Pathfinding against the rules of docs/design/combat-map.md §6–§7.

var pathfinder := Pathfinder.new(MovementRulesFactory.new())


func _reach(state: BattleState, unit_id: int = 1) -> Reachability:
	return pathfinder.reachable(state, state.unit(unit_id))


func test_design_doc_worked_example() -> void:
	# docs/design/combat-map.md §6.7
	var state := BattleBuilder.new().map(["A.,.", ".W..", "...."]).unit(1, Vector2i(0, 0), 1, 5).build()
	var r := _reach(state)
	var expected := [
		[0, 2, 6, 8],
		[2, -1, 8, 9],
		[4, 6, 8, 10],
	]
	for y in 3:
		for x in 4:
			assert_eq(r.cost_to(Vector2i(x, y)), expected[y][x], "cost at (%d,%d)" % [x, y])


func test_budget_is_inclusive() -> void:
	var state := BattleBuilder.new().map(["......"]).unit(1, Vector2i(0, 0), 1, 5).build()
	var r := _reach(state)
	assert_true(r.can_stop_at(Vector2i(5, 0)), "5 orthogonal steps = 10 = budget")


func test_diagonals_cost_three() -> void:
	var state := BattleBuilder.new().map(["....", "....", "...."]).unit(1, Vector2i(0, 0)).build()
	assert_eq(_reach(state).cost_to(Vector2i(2, 2)), 6)


func test_corner_cut_past_enemy_is_not_allowed_but_past_ally_is() -> void:
	var with_enemy := BattleBuilder.new().map(["..", ".."]) \
		.unit(1, Vector2i(0, 0)).unit(2, Vector2i(0, 1)).build()
	assert_eq(_reach(with_enemy).cost_to(Vector2i(1, 1)), 4, "must go around: 2 + 2")
	var with_ally := BattleBuilder.new().map(["..", ".."]) \
		.unit(1, Vector2i(0, 0)).unit(1, Vector2i(0, 1)).build()
	assert_eq(_reach(with_ally).cost_to(Vector2i(1, 1)), 3)


func test_1x1_passes_a_one_wide_gap_but_2x2_does_not() -> void:
	var rows := ["......", "WWW.WW", "......", "......"]
	var small := BattleBuilder.new().map(rows).unit(1, Vector2i(3, 2), 1, 10).build()
	assert_true(_reach(small).can_stop_at(Vector2i(3, 0)))
	var big := BattleBuilder.new().map(rows).unit(1, Vector2i(2, 2), 2, 10).build()
	for anchor in _reach(big).reachable_anchors():
		assert_true(anchor.y >= 2, "2x2 must not get past the wall, reached %s" % anchor)


func test_passes_through_ally_but_cannot_stop_on_it() -> void:
	var state := BattleBuilder.new().map(["..."]) \
		.unit(1, Vector2i(0, 0)).unit(1, Vector2i(1, 0)).build()
	var r := _reach(state)
	assert_true(r.is_reachable(Vector2i(1, 0)))
	assert_false(r.can_stop_at(Vector2i(1, 0)))
	assert_true(r.can_stop_at(Vector2i(2, 0)))


func test_enemy_blocks_the_corridor() -> void:
	var state := BattleBuilder.new().map(["..."]) \
		.unit(1, Vector2i(0, 0)).unit(2, Vector2i(1, 0)).build()
	assert_false(_reach(state).is_reachable(Vector2i(2, 0)))


func test_large_unit_passes_through_large_ally() -> void:
	var state := BattleBuilder.new().map(["......", "......"]) \
		.unit(1, Vector2i(0, 0), 2, 5).unit(1, Vector2i(2, 0), 2).build()
	var r := _reach(state)
	assert_false(r.can_stop_at(Vector2i(2, 0)))
	assert_false(r.can_stop_at(Vector2i(1, 0)), "would overlap the ally")
	assert_true(r.can_stop_at(Vector2i(4, 0)))


func test_flyer_crosses_wall_and_enemy_but_cannot_land_on_them() -> void:
	var state := BattleBuilder.new().map([".W.~."]) \
		.flyer(1, Vector2i(0, 0)).unit(2, Vector2i(2, 0)).build()
	var r := _reach(state)
	assert_true(r.is_reachable(Vector2i(1, 0)))
	assert_false(r.can_stop_at(Vector2i(1, 0)), "wall")
	assert_false(r.can_stop_at(Vector2i(2, 0)), "enemy")
	assert_false(r.can_stop_at(Vector2i(3, 0)), "water")
	assert_true(r.can_stop_at(Vector2i(4, 0)))
	assert_eq(r.cost_to(Vector2i(4, 0)), 8)


func test_flyer_ignores_terrain_cost_and_corner_cutting() -> void:
	var state := BattleBuilder.new().map([".,,", "W.."]).flyer(1, Vector2i(0, 0)).build()
	var r := _reach(state)
	assert_eq(r.cost_to(Vector2i(2, 0)), 4)
	assert_eq(r.cost_to(Vector2i(1, 1)), 3)


func test_zero_move_reaches_nothing() -> void:
	var state := BattleBuilder.new().map([".."]).unit(1, Vector2i(0, 0), 1, 0).build()
	assert_eq(_reach(state).stoppable_anchors().size(), 0)


func test_path_to_excludes_start_and_ends_at_target() -> void:
	var state := BattleBuilder.new().map(["...", "...", "..."]).unit(1, Vector2i(0, 0)).build()
	var r := _reach(state)
	assert_eq(r.path_to(Vector2i(2, 2)), [Vector2i(1, 1), Vector2i(2, 2)])
	assert_eq(r.path_to(Vector2i(0, 0)), [])


func test_path_to_unreachable_is_empty() -> void:
	var state := BattleBuilder.new().map([".W."]).unit(1, Vector2i(0, 0)).build()
	assert_eq(_reach(state).path_to(Vector2i(2, 0)), [])


func test_results_are_deterministic() -> void:
	var rows := ["........", ".,,..W..", "..W..,..", "........"]
	var first := _reach(BattleBuilder.new().map(rows).unit(1, Vector2i(0, 0), 1, 6).build())
	var second := _reach(BattleBuilder.new().map(rows).unit(1, Vector2i(0, 0), 1, 6).build())
	assert_eq(first.stoppable_anchors(), second.stoppable_anchors())
	for anchor in first.stoppable_anchors():
		assert_eq(first.path_to(anchor), second.path_to(anchor), str(anchor))


func test_best_stop_covering_picks_cheapest_anchor_containing_cell() -> void:
	var state := BattleBuilder.new().map(["......", "......", "......"]).unit(1, Vector2i(0, 0), 2, 5).build()
	var r := _reach(state)
	assert_eq(r.best_stop_covering(Vector2i(3, 1)), Vector2i(2, 0))
	assert_eq(r.best_stop_covering(Vector2i(0, 0)), Reachability.NO_ANCHOR, "start is not a move")


func test_best_stop_covering_returns_no_anchor_when_none() -> void:
	var state := BattleBuilder.new().map([".W"]).unit(1, Vector2i(0, 0)).build()
	assert_eq(_reach(state).best_stop_covering(Vector2i(1, 0)), Reachability.NO_ANCHOR)


func _search(state: BattleState, sources: Array[Vector2i], budget: int = Pathfinder.UNLIMITED) -> Reachability:
	return pathfinder.search(state, state.unit(1), sources, budget)


func test_search_from_two_sources_takes_the_nearer() -> void:
	var state := BattleBuilder.new().map(["......."]).unit(1, Vector2i(0, 0)).build()
	var r := _search(state, [Vector2i(0, 0), Vector2i(6, 0)])
	assert_eq(r.cost_to(Vector2i(2, 0)), 4)
	assert_eq(r.cost_to(Vector2i(5, 0)), 2)


func test_unlimited_budget_reaches_the_far_end() -> void:
	var state := BattleBuilder.new().map([".".repeat(30)]).unit(1, Vector2i(0, 0)).build()
	assert_eq(_search(state, [Vector2i(0, 0)]).cost_to(Vector2i(29, 0)), 58)


func test_a_source_reachable_from_another_source_keeps_cost_zero() -> void:
	var state := BattleBuilder.new().map(["......."]).unit(1, Vector2i(0, 0)).build()
	var r := _search(state, [Vector2i(0, 0), Vector2i(2, 0)])
	assert_eq(r.cost_to(Vector2i(2, 0)), 0)
	assert_eq(r.cost_to(Vector2i(1, 0)), 2)
	assert_false(r.reachable_anchors().has(Vector2i(2, 0)), "sources are not moves")
	assert_false(r.can_stop_at(Vector2i(2, 0)))


func test_multi_source_path_ends_at_the_nearest_source() -> void:
	var state := BattleBuilder.new().map(["......."]).unit(1, Vector2i(0, 0)).build()
	var r := _search(state, [Vector2i(0, 0), Vector2i(6, 0)])
	assert_eq(r.path_to(Vector2i(5, 0)), [Vector2i(5, 0)])
	assert_eq(r.path_to(Vector2i(4, 0)), [Vector2i(5, 0), Vector2i(4, 0)])
	assert_eq(r.path_to(Vector2i(6, 0)), [])


func test_search_budget_limits_when_given() -> void:
	var state := BattleBuilder.new().map(["......."]).unit(1, Vector2i(0, 0)).build()
	var r := _search(state, [Vector2i(0, 0)], 4)
	assert_eq(r.cost_to(Vector2i(2, 0)), 4)
	assert_eq(r.cost_to(Vector2i(3, 0)), -1)
