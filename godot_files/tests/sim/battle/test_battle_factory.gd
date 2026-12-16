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
	var r := BattleFactory.from_scenario(scenario, RulesData.load_default(), 1)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "overlaps")


func test_out_of_bounds_placement_is_rejected() -> void:
	var scenario := BattleBuilder.new().map(["..", ".."]).unit(1, Vector2i(1, 1), 2).scenario()
	assert_false(BattleFactory.from_scenario(scenario, RulesData.load_default(), 1).is_ok())


func test_placement_on_impassable_terrain_is_rejected() -> void:
	var scenario := BattleBuilder.new().map([".W"]).unit(1, Vector2i(1, 0)).scenario()
	assert_false(BattleFactory.from_scenario(scenario, RulesData.load_default(), 1).is_ok())


func test_invalid_map_is_rejected() -> void:
	var scenario := BattleBuilder.new().map(["..."]).scenario()
	scenario.map.terrain = PackedByteArray([0])
	assert_false(BattleFactory.from_scenario(scenario, RulesData.load_default(), 1).is_ok())


func test_missing_map_is_rejected() -> void:
	var scenario := BattleScenarioDef.new()
	assert_false(BattleFactory.from_scenario(scenario, RulesData.load_default(), 1).is_ok())


func test_invalid_unit_definition_is_rejected() -> void:
	var b := BattleBuilder.new().map(["..."]).unit(1, Vector2i(0, 0)).with_stats({&"atack": 3})
	var r := BattleFactory.from_scenario(b.scenario(), b.rules(), 1)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "atack")


func test_zero_count_is_rejected() -> void:
	var b := BattleBuilder.new().map(["..."]).unit(1, Vector2i(0, 0)).count(0)
	assert_false(BattleFactory.from_scenario(b.scenario(), b.rules(), 1).is_ok())


func test_units_get_stats_health_and_pools() -> void:
	var state := BattleBuilder.new().map(["..."]).unit(1, Vector2i(0, 0)) \
		.with_stats({StatIds.HP: 12, StatIds.ATTACK: 6, StatIds.MAX_ENERGY: 10}).count(8).build()
	var u := state.unit(1)
	assert_eq(u.stats.value(StatIds.ATTACK), 6)
	assert_eq(u.health.count, 8)
	assert_eq(u.health.top_hp, 12)
	assert_eq(u.pools.pool(&"energy").current, 10)
	assert_eq(u.move_budget(), 10, "movement 5 from the builder default")


func test_same_definition_shares_one_compiled_type() -> void:
	var def := UnitDef.create(&"shared", {StatIds.HP: 5})
	var b := BattleBuilder.new().map(["..."])
	var scenario := BattleScenarioDef.create(b.scenario().map,
		[UnitPlacement.create(def, 1, Vector2i(0, 0)), UnitPlacement.create(def, 2, Vector2i(2, 0))])
	var state: BattleState = BattleFactory.from_scenario(scenario, b.rules(), 1).value
	assert_same(state.unit(1).type, state.unit(2).type)
	assert_ne(state.unit(1).stats, state.unit(2).stats, "but each unit has its own stat block")


func test_commanders_get_ids_after_units_in_side_order() -> void:
	var state := BattleBuilder.new().map(["...."]) \
		.unit(1, Vector2i(0, 0)).unit(2, Vector2i(2, 0)) \
		.commander(2).commander(1).build()
	assert_not_null(state)
	assert_eq(state.commander_of(1).id, 3)
	assert_eq(state.commander_of(2).id, 4)
	assert_eq(state.commander(3).side, 1)


func test_two_commanders_on_one_side_are_rejected() -> void:
	var b := BattleBuilder.new().map(["..."]).unit(1, Vector2i(0, 0)).commander(1)
	var s := b.scenario()
	s.commanders.append(CommanderPlacement.create(1, CommanderDef.create(&"extra")))
	var r := BattleFactory.from_scenario(s, b.rules(), 1)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "side 1 has more than one commander")


func test_commander_placement_without_commander_is_rejected() -> void:
	var s := BattleBuilder.new().map(["..."]).unit(1, Vector2i(0, 0)).scenario()
	s.commanders.append(CommanderPlacement.create(1, null))
	var r := BattleFactory.from_scenario(s, RulesData.load_default(), 1)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "commander placement 0 has no commander")


func test_invalid_commander_definition_is_rejected() -> void:
	var b := BattleBuilder.new().map(["..."]).unit(1, Vector2i(0, 0)).commander(1, {&"hp": 3})
	var r := BattleFactory.from_scenario(b.scenario(), b.rules(), 1)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "hp")


func test_commander_side_is_a_battle_side() -> void:
	var state := BattleBuilder.new().map(["..."]).unit(1, Vector2i(0, 0)).commander(3).build()
	assert_true(state.relations.side_ids().has(3))


# --- Deploy zones (combat-map.md §13) -----------------------------------------------------------------

func _zone_cells(x0: int, x1: int, rows: int) -> Array:
	var cells: Array = []
	for y in rows:
		for x in range(x0, x1 + 1):
			cells.append(Vector2i(x, y))
	return cells


func _zoned(b: BattleBuilder) -> BattleBuilder:
	return b.map(["......", "......"]).deploy_zone([1], _zone_cells(0, 1, 2)).deploy_zone([2], _zone_cells(4, 5, 2))


func test_placements_inside_their_zone_are_accepted() -> void:
	var state := _zoned(BattleBuilder.new()).unit(1, Vector2i(0, 0), 2).unit(2, Vector2i(5, 1)).build()
	assert_not_null(state)


func test_placement_outside_its_zone_is_rejected() -> void:
	var b := _zoned(BattleBuilder.new()).unit(1, Vector2i(2, 0)).unit(2, Vector2i(5, 1))
	var r := BattleFactory.from_scenario(b.scenario(), b.rules(), 1)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "placement 0 is outside side 1's deploy zone")


func test_footprint_must_lie_wholly_inside_the_zone() -> void:
	var b := _zoned(BattleBuilder.new()).unit(1, Vector2i(1, 0), 2).unit(2, Vector2i(5, 1))
	var r := BattleFactory.from_scenario(b.scenario(), b.rules(), 1)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "outside side 1's deploy zone")


func test_a_side_in_two_zones_is_rejected() -> void:
	var b := _zoned(BattleBuilder.new()).deploy_zone([1], [Vector2i(2, 0)]).unit(1, Vector2i(0, 0))
	var r := BattleFactory.from_scenario(b.scenario(), b.rules(), 1)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "side 1 is in more than one deploy zone")


func test_zone_cells_must_be_in_bounds_and_passable() -> void:
	var b := BattleBuilder.new().map(["..~.", "...."]).deploy_zone([1], [Vector2i(2, 0)]) \
		.deploy_zone([2], [Vector2i(9, 9)]).unit(1, Vector2i(0, 0))
	var r := BattleFactory.from_scenario(b.scenario(), b.rules(), 1)
	assert_false(r.is_ok())
	assert_eq(r.errors.size(), 2)


func test_a_side_without_a_zone_cannot_place_when_zones_exist() -> void:
	var b := _zoned(BattleBuilder.new()).unit(3, Vector2i(0, 0))
	var r := BattleFactory.from_scenario(b.scenario(), b.rules(), 1)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "outside side 3's deploy zone")


func test_no_zones_means_no_rule() -> void:
	assert_not_null(BattleBuilder.new().map(["...."]).unit(1, Vector2i(3, 0)).build())
