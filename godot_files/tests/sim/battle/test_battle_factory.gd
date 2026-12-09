extends GutTest


func test_builds_units_with_ids_in_placement_order() -> void:
	var state := BattleBuilder.new().map(["....", "...."]) \
		.unit(1, Vector2i(0, 0)).unit(2, Vector2i(2, 0), 2).build()
	assert_not_null(state)
	assert_eq(state.sorted_unit_ids(), [1, 2])
	assert_eq(state.unit(2).anchor, Vector2i(2, 0))
	assert_eq(state.unit(2).size(), 2)


func test_occupancy_is_filled_for_whole_footprint() -> void:
	var state := BattleBuilder.new().map(["....", "...."]).unit(1, Vector2i(2, 0), 2).build()
	for cell in [Vector2i(2, 0), Vector2i(3, 0), Vector2i(2, 1), Vector2i(3, 1)]:
		assert_eq(state.occupancy.unit_at(cell), 1, str(cell))
	assert_eq(state.occupancy.unit_at(Vector2i(1, 0)), OccupancyMap.EMPTY)


func test_relations_include_all_sides_and_alliances() -> void:
	var state := BattleBuilder.new().map(["..."]) \
		.unit(1, Vector2i(0, 0)).unit(2, Vector2i(1, 0)).unit(3, Vector2i(2, 0)) \
		.alliance([1, 2]).build()
	assert_eq(state.relations.side_ids(), PackedInt32Array([1, 2, 3]))
	assert_true(state.relations.is_friendly(1, 2))
	assert_true(state.relations.is_hostile(2, 3))


func test_overlapping_placements_are_rejected() -> void:
	var scenario := BattleBuilder.new().map(["...", "..."]) \
		.unit(1, Vector2i(0, 0), 2).unit(2, Vector2i(1, 1)).scenario()
	var r := BattleFactory.from_scenario(scenario)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "overlaps")


func test_out_of_bounds_placement_is_rejected() -> void:
	var scenario := BattleBuilder.new().map(["..", ".."]).unit(1, Vector2i(1, 1), 2).scenario()
	assert_false(BattleFactory.from_scenario(scenario).is_ok())


func test_placement_on_impassable_terrain_is_rejected() -> void:
	var scenario := BattleBuilder.new().map([".W"]).unit(1, Vector2i(1, 0)).scenario()
	assert_false(BattleFactory.from_scenario(scenario).is_ok())


func test_invalid_map_is_rejected() -> void:
	var scenario := BattleBuilder.new().map(["..."]).scenario()
	scenario.map.terrain = PackedByteArray([0])
	assert_false(BattleFactory.from_scenario(scenario).is_ok())


func test_missing_map_is_rejected() -> void:
	var scenario := BattleScenarioDef.new()
	assert_false(BattleFactory.from_scenario(scenario).is_ok())
