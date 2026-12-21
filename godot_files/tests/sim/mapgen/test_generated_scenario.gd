extends GutTest
## Scenario from a generated map (procedural-battle-maps.md §3.2, combat-map.md §13): the demo template's armies
## auto-deployed into the alliance zones, and the generated state working with the existing rules (M8 sites,
## flyers and water, line of sight).

const DEMO := "res://data/scenarios/demo_sandbox.tres"
const PRESETS_DIR := "res://data/mapgen/presets/"
const BIOME_PATH := "res://data/mapgen/biomes/plains.tres"

var _rules := RulesData.load_default()
var _services := BattleServices.create_default(_rules)
var _biome: MapGenBiome = load(BIOME_PATH)


func _preset(id: String) -> MapGenPreset:
	return load(PRESETS_DIR + id + ".tres")


func _generate(template: BattleScenarioDef, preset: MapGenPreset, seed_value: int,
		size_class: int = MapSizeClass.SMALL) -> GeneratedBattleMap:
	var request := GeneratedScenarioBuilder.request_for(template, preset, _biome, seed_value, _rules)
	request.size_class = size_class
	return _services.mapgen.generate(request)


func _demo_built() -> Array:
	var template: BattleScenarioDef = load(DEMO)
	var generated := _generate(template, _preset("open"), 1)
	var built := GeneratedScenarioBuilder.build(template, generated, _rules)
	return [template, generated, built]


func test_request_reads_alliances_and_footprints_from_the_template() -> void:
	var template: BattleScenarioDef = load(DEMO)
	var request := GeneratedScenarioBuilder.request_for(template, _preset("open"), _biome, 7, _rules)
	assert_eq(request.alliances.size(), 2)
	assert_eq(request.alliances[0], PackedInt32Array([1, 2]))
	assert_eq(request.alliances[1], PackedInt32Array([3]))
	assert_eq(request.max_footprint, 1, "magi and assassins are 1x1")
	assert_eq(request.seed, 7)
	assert_true(request.validate().is_empty(), str(request.validate()))


func test_request_for_can_force_the_map_size() -> void:
	var template: BattleScenarioDef = load(DEMO)
	var auto := GeneratedScenarioBuilder.request_for(template, _preset("open"), _biome, 7, _rules)
	assert_eq(auto.size_class, MapSizeClass.SMALL, "the demo armies pick small by themselves")
	var large := GeneratedScenarioBuilder.request_for(template, _preset("open"), _biome, 7, _rules,
			MapSizeClass.LARGE)
	assert_eq(large.size_class, MapSizeClass.LARGE)
	var built := GeneratedScenarioBuilder.build(template, _services.mapgen.generate(large), _rules)
	assert_true(built.is_ok(), str(built.errors))
	assert_eq(Vector2i(built.value.map.width, built.value.map.height), MapSizeClass.size_of(MapSizeClass.LARGE))


func test_demo_template_is_deployed_inside_its_alliance_zones() -> void:
	var parts := _demo_built()
	var template: BattleScenarioDef = parts[0]
	var generated: GeneratedBattleMap = parts[1]
	var built: SimResult = parts[2]
	assert_true(built.is_ok(), str(built.errors))
	var scenario: BattleScenarioDef = built.value
	assert_eq(scenario.placements.size(), template.placements.size())
	assert_eq(scenario.deploy_zones.size(), 2)
	assert_eq(scenario.deploy_zones[0].sides, PackedInt32Array([1, 2]))
	assert_eq(scenario.deploy_zones[1].sides, PackedInt32Array([3]))
	var taken: Dictionary[Vector2i, bool] = {}
	for p in scenario.placements:
		var size: int = (_rules.unit_types.get_type(p.unit).value as UnitType).size
		var zone := scenario.deploy_zones[0] if scenario.deploy_zones[0].has_side(p.side) else scenario.deploy_zones[1]
		for cell in Footprint.cells(p.anchor, size):
			assert_true(zone.cells.has(cell), "side %d cell %s inside its zone" % [p.side, cell])
			assert_false(taken.has(cell), "no overlap at %s" % cell)
			taken[cell] = true
	var factory := BattleFactory.from_scenario(scenario, _rules, 1)
	assert_true(factory.is_ok(), str(factory.errors))
	# M9.1: the site count varies per map (a skipped pick drops a pair); the centre is always there.
	assert_gte(generated.sites.size(), 1)
	assert_eq(scenario.objectives.sites.size(), generated.sites.size())


func test_sites_are_a_b_c_in_row_major_order() -> void:
	var parts := _demo_built()
	var generated: GeneratedBattleMap = parts[1]
	var scenario: BattleScenarioDef = (parts[2] as SimResult).value
	var sites := scenario.objectives.sites
	assert_gte(sites.size(), 1)
	assert_eq(sites.size(), generated.sites.size())
	for i in sites.size():
		assert_eq(sites[i].id, StringName(String.chr(65 + i)))
		assert_eq(sites[i].display_name, "Site %s" % String.chr(65 + i))
		assert_eq(sites[i].cell, generated.sites[i].cell)
		if i > 0:
			var a := sites[i - 1].cell
			var b := sites[i].cell
			assert_true(a.y < b.y or (a.y == b.y and a.x < b.x), "%s before %s (row-major)" % [a, b])


## A map with several sites (open, LARGE, seed 2: the centre and two field pairs) names them A, B, C… in
## row-major order.
func test_many_sites_are_lettered_in_row_major_order() -> void:
	var template: BattleScenarioDef = load(DEMO)
	var generated := _generate(template, _preset("open"), 2, MapSizeClass.LARGE)
	var built := GeneratedScenarioBuilder.build(template, generated, _rules)
	assert_true(built.is_ok(), str(built.errors))
	var sites := (built.value as BattleScenarioDef).objectives.sites
	assert_gte(sites.size(), 3, "this map has several sites")
	assert_eq(sites.size(), generated.sites.size())
	for i in sites.size():
		assert_eq(sites[i].id, StringName(String.chr(65 + i)))
		assert_eq(sites[i].cell, generated.sites[i].cell)
		if i > 0:
			var a := sites[i - 1].cell
			var b := sites[i].cell
			assert_true(a.y < b.y or (a.y == b.y and a.x < b.x), "%s before %s (row-major)" % [a, b])


func test_commanders_alliances_and_primaries_are_copied_and_template_is_untouched() -> void:
	var parts := _demo_built()
	var template: BattleScenarioDef = parts[0]
	var scenario: BattleScenarioDef = (parts[2] as SimResult).value
	assert_eq(scenario.commanders.size(), template.commanders.size())
	assert_eq(scenario.alliances, template.alliances)
	assert_eq(scenario.objectives.primaries.size(), template.objectives.primaries.size())
	assert_ne(scenario.objectives, template.objectives)
	assert_eq(template.objectives.sites.size(), 3, "the template keeps its own sites")
	assert_true(template.deploy_zones.is_empty())
	assert_ne(scenario.map, template.map)


func test_building_twice_gives_identical_placements() -> void:
	var template: BattleScenarioDef = load(DEMO)
	var a: BattleScenarioDef = GeneratedScenarioBuilder.build(template,
		_generate(template, _preset("open"), 1), _rules).value
	var b: BattleScenarioDef = GeneratedScenarioBuilder.build(template,
		_generate(template, _preset("open"), 1), _rules).value
	assert_eq(a.placements.size(), b.placements.size())
	for i in a.placements.size():
		assert_eq([a.placements[i].side, a.placements[i].anchor, a.placements[i].count],
			[b.placements[i].side, b.placements[i].anchor, b.placements[i].count])


func test_placements_keep_the_template_order() -> void:
	var template: BattleScenarioDef = load(DEMO)
	var scenario: BattleScenarioDef = (_demo_built()[2] as SimResult).value
	for i in template.placements.size():
		assert_eq([scenario.placements[i].unit, scenario.placements[i].side, scenario.placements[i].count],
			[template.placements[i].unit, template.placements[i].side, template.placements[i].count],
			"placement %d is the template's" % i)


## `n` titans (3x3) per side: deploy area 9n per alliance (72 for 8, so the request asks for LARGE).
func _titan_template(n: int) -> BattleScenarioDef:
	var titan: UnitDef = TestContent.unit_def(&"titan")
	var b := BattleBuilder.new().map(["...", "..."])
	for side in [1, 2]:
		for i in n:
			b.typed_unit(titan, side, Vector2i(0, 0))
	return b.scenario()


## Generates for the titan template and checks the zones hold 150 % of the army and the scenario builds.
func _check_titans_deploy(n: int, id: String) -> void:
	var template := _titan_template(n)
	var area := 9 * n
	var request := GeneratedScenarioBuilder.request_for(template, _preset(id), _biome, 1, _rules)
	assert_eq(request.deploy_area, [area, area] as Array[int])
	assert_eq(request.size_class, MapSizeClass.LARGE)
	var generated := _services.mapgen.generate(request)
	for slot in 2:
		var passable := 0
		for cell: Vector2i in generated.deploy_zones[slot]["cells"]:
			if generated.map.terrain_at(cell).passable:
				passable += 1
		assert_gte(passable * 100, 150 * area, "%s: zone %d holds 150 %% of the army's area (%d cells)" % [
				id, slot, passable])
	var built := GeneratedScenarioBuilder.build(template, generated, _rules)
	assert_true(built.is_ok(), "%s: %s" % [id, built.errors])
	if built.is_ok():
		assert_eq((built.value as BattleScenarioDef).placements.size(), 2 * n)
		assert_true(BattleFactory.from_scenario(built.value, _rules, 1).is_ok(), id)


func test_eight_titans_a_side_get_zones_deep_enough_to_deploy() -> void:
	for id in ["open", "chokepoints", "flanks"]:
		_check_titans_deploy(8, id)


## Nine titans need 8 columns: more Deepen rounds than chokepoints allows, so before the frame sized the zones
## every attempt failed capacity and the 3-deep fallback could not hold the army.
func test_nine_titans_a_side_deploy_on_chokepoints() -> void:
	_check_titans_deploy(9, "chokepoints")


func test_auto_deploy_under_point_symmetry_mirrors_slot_0_through_the_centre() -> void:
	var defs: Array[UnitDef] = [TestContent.unit_def(&"titan"), TestContent.unit_def(&"trooper"),
			TestContent.unit_def(&"walker"), TestContent.unit_def(&"trooper")]
	var b := BattleBuilder.new().map(["...", "..."])
	for side in [1, 2]:
		for def in defs:
			b.typed_unit(def, side, Vector2i(0, 0))
	var template := b.scenario()
	var preset := _preset("open")
	assert_eq(preset.symmetry, MapGenPreset.Symmetry.POINT)
	var generated := _generate(template, preset, 1)
	assert_eq(generated.symmetry, MapGenPreset.Symmetry.POINT)
	var built := GeneratedScenarioBuilder.build(template, generated, _rules)
	assert_true(built.is_ok(), str(built.errors))
	var placements := (built.value as BattleScenarioDef).placements
	var w := generated.map.width
	var h := generated.map.height
	for k in defs.size():
		var west := placements[k]
		var east := placements[defs.size() + k]
		assert_eq([west.side, east.side], [1, 2])
		var s: int = (_rules.unit_types.get_type(west.unit).value as UnitType).size
		assert_eq(east.anchor, Vector2i(w - s - west.anchor.x, h - s - west.anchor.y),
				"stack %d of side 2 is the point image of side 1's" % k)


func test_a_zone_too_small_for_the_army_fails_with_an_error() -> void:
	var template: BattleScenarioDef = load(DEMO)
	var generated := _generate(template, _preset("open"), 1)
	var tiny: Array[Vector2i] = [generated.deploy_zones[0]["cells"][0]]
	generated.deploy_zones[0]["cells"] = tiny
	var r := GeneratedScenarioBuilder.build(template, generated, _rules)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "do not fit")


# --- Generated maps work with the existing rules (Review Focus 5) --------------------------------------

func _duel_template() -> BattleScenarioDef:
	var b := BattleBuilder.new().map(["...", "..."]) \
		.unit(1, Vector2i(0, 0), 1, 40).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(2, 1)).with_stats({StatIds.SPEED: 1}) \
		.site(&"x", Vector2i(1, 0), "X")
	return b.scenario()


## Opens the battle and confirms every side's deployment as placed (generated maps have deploy zones), so round 1
## starts.
func _start_after_deployment(state: BattleState) -> void:
	_services.engine.start_battle(state)
	while state.deployment.is_open():
		var r := _services.engine.submit(state, ConfirmDeploymentOrder.new(state.deployment.current_side()))
		assert_true(r.is_ok(), r.message)


func test_ending_a_move_on_generated_site_a_captures_it() -> void:
	var template := _duel_template()
	var generated := _generate(template, _preset("open"), 1)
	var built := GeneratedScenarioBuilder.build(template, generated, _rules)
	assert_true(built.is_ok(), str(built.errors))
	var state: BattleState = BattleFactory.from_scenario(built.value, _rules, 1).value
	_start_after_deployment(state)
	var unit := state.unit(state.turns.active_id())
	assert_eq(unit.side, 1)
	var site_a := (built.value as BattleScenarioDef).objectives.sites[0]
	var reach := _services.pathfinder.reachable(state, unit)
	var stop := reach.best_stop_covering(site_a.cell)
	assert_ne(stop, Reachability.NO_ANCHOR, "site A is reachable")
	var r := _services.engine.submit(state, MoveOrder.new(unit.id, reach.path_to(stop)))
	assert_true(r.is_ok(), r.message)
	var captured := false
	for e in r.events:
		if e is SiteCapturedEvent and e.site_id == &"A":
			captured = true
	assert_true(captured, "site A captured by ending the move on it")


func test_a_flyer_cannot_end_on_water_of_a_generated_map() -> void:
	var preset: MapGenPreset = _preset("open").duplicate()
	preset.fill_weights = {TerrainRole.WATER: 25}
	var b := BattleBuilder.new().map(["...", "..."]) \
		.flyer(1, Vector2i(0, 0), 1, 40).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(2, 1))
	var template := b.scenario()
	var generated := _generate(template, preset, 3)
	var built := GeneratedScenarioBuilder.build(template, generated, _rules)
	assert_true(built.is_ok(), str(built.errors))
	var state: BattleState = BattleFactory.from_scenario(built.value, _rules, 1).value
	var flyer := state.unit(1)
	var reach := _services.pathfinder.reachable(state, flyer)
	var flown_over: Array[Vector2i] = []
	for cell in reach.reachable_anchors():
		if state.grid.terrain_at(cell).id == &"water":
			flown_over.append(cell)
	assert_false(flown_over.is_empty(), "the flyer can reach water cells")
	var handler := MoveOrderHandler.new(_services.rules_factory)
	for cell in flown_over:
		assert_false(reach.can_stop_at(cell), "a flyer cannot end on water at %s" % cell)
		var v := handler.validate(state, MoveOrder.new(1, reach.path_to(cell)))
		assert_false(v.is_ok(), "ending a move on water at %s is rejected" % cell)
		assert_eq(v.code, MoveOrderHandler.Code.CANNOT_STOP)


## Zones deep enough to leave no room for any slot's picks: the generator places the centre instead (§5.2), so a
## take-and-hold scenario always has a site, and the scenario still builds and starts.
func test_deep_zones_still_get_the_centre_site() -> void:
	var template: BattleScenarioDef = load(DEMO)
	for id in ["open", "flanks"]:
		var request := GeneratedScenarioBuilder.request_for(template, _preset(id), _biome, 3, _rules)
		request.size_class = MapSizeClass.LARGE
		request.deploy_area = [110, 110] as Array[int]
		request.max_footprint = 3  # deep zones sized for a 3x3 stack, whatever the demo fields
		var generated := _services.mapgen.generate(request)
		assert_gte(generated.sites.size(), 1, "%s: at least one site" % id)
		assert_true(generated.metrics.centre_fallback_site, "%s: the centre fallback placed it" % id)
		var size := MapSizeClass.size_of(MapSizeClass.LARGE)
		var centre := Vector2i((size.x - 1) / 2, (size.y - 1) / 2)
		var cells: Array[Vector2i] = []
		for s in generated.sites:
			cells.append(s.cell)
		assert_true(cells.has(centre), "%s: the centre cell is a site (%s)" % [id, cells])
		var built := GeneratedScenarioBuilder.build(template, generated, _rules)
		assert_true(built.is_ok(), "%s: %s" % [id, built.errors])
		if built.is_ok():
			var factory := BattleFactory.from_scenario(built.value, _rules, 1)
			assert_true(factory.is_ok(), "%s: %s" % [id, factory.errors])


func test_line_of_sight_runs_on_the_generated_state() -> void:
	var b := BattleBuilder.new().map(["...", "..."]) \
		.unit(1, Vector2i(0, 0)).unit(1, Vector2i(0, 1)).unit(2, Vector2i(2, 1))
	var template := b.scenario()
	var built := GeneratedScenarioBuilder.build(template, _generate(template, _preset("open"), 1), _rules)
	var state: BattleState = BattleFactory.from_scenario(built.value, _rules, 1).value
	var a := state.unit(1)
	var c := state.unit(2)
	assert_eq(a.anchor.x, c.anchor.x, "allies deploy in the same column")
	assert_eq(absi(a.anchor.y - c.anchor.y), 1, "and next to each other")
	assert_true(LineOfSight.can_see(state, a, a.anchor, c), "adjacent units see each other")
