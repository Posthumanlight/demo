extends GutTest


func test_move_updates_cells_and_anchor() -> void:
	var state := BattleBuilder.new().map(["....", "....", "...."]).unit(1, Vector2i(0, 0), 2).build()
	var u := state.unit(1)
	state.move_unit(u, Vector2i(2, 1))
	assert_eq(u.anchor, Vector2i(2, 1))
	assert_eq(state.occupancy.unit_at(Vector2i(0, 0)), OccupancyMap.EMPTY)
	assert_eq(state.occupancy.unit_at(Vector2i(1, 1)), OccupancyMap.EMPTY)
	assert_eq(state.occupancy.unit_at(Vector2i(2, 1)), 1)
	assert_eq(state.occupancy.unit_at(Vector2i(3, 2)), 1)


func test_overlapping_move_keeps_overlap_cells_occupied() -> void:
	var state := BattleBuilder.new().map(["...", "..."]).unit(1, Vector2i(0, 0), 2).build()
	state.move_unit(state.unit(1), Vector2i(1, 0))
	assert_eq(state.occupancy.unit_at(Vector2i(1, 0)), 1)
	assert_eq(state.occupancy.unit_at(Vector2i(2, 1)), 1)
	assert_eq(state.occupancy.unit_at(Vector2i(0, 1)), OccupancyMap.EMPTY)
