extends GutTest
## SandboxArmyEditor (demo only, docs/design/deployment.md "Sandbox demo"): edits the scenario's army during
## turn 0 and the sandbox rebuilds the battle from it.

var rules: RulesData
var services: BattleServices


func before_all() -> void:
	rules = RulesData.load_default()
	services = BattleServices.create_default(rules)


## 6x3 map; side 1's zone x 0..1, side 2's x 4..5. Units 1, 2 on side 1, unit 3 on side 2.
func _scenario(west_cells: Array = []) -> BattleScenarioDef:
	var west: Array = west_cells.duplicate()
	var east: Array = []
	for y in 3:
		for x in 2:
			if west_cells.is_empty():
				west.append(Vector2i(x, y))
			east.append(Vector2i(x + 4, y))
	var b := BattleBuilder.new().with_rules(rules).map(["......", "......", "......"]) \
		.unit(1, Vector2i(0, 0)).unit(1, Vector2i(1, 0)).unit(2, Vector2i(5, 2))
	return b.deploy_zone([1], west).deploy_zone([2], east).scenario()


func _state(scenario: BattleScenarioDef) -> BattleState:
	var result := BattleFactory.from_scenario(scenario, rules, 1)
	assert_true(result.is_ok(), str(result.errors))
	return result.value


func _def() -> UnitDef:
	return UnitDef.create(&"added", {StatIds.SIZE: 1}, [], UnitDef.MODE_GROUND)


func _rng(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	return rng


func test_current_scenario_reanchors_from_state() -> void:
	var scenario := _scenario()
	var state := _state(scenario)
	services.engine.start_battle(state)
	assert_true(services.engine.submit(state, RedeployOrder.new(1, Vector2i(0, 2))).is_ok())
	var edited := SandboxArmyEditor.current_scenario(scenario, state)
	assert_eq(edited.placements[0].anchor, Vector2i(0, 2))
	assert_eq(edited.placements[1].anchor, Vector2i(1, 0))
	assert_eq(scenario.placements[0].anchor, Vector2i(0, 0), "the original scenario is unchanged")
	assert_eq(edited.map, scenario.map)
	assert_eq(edited.deploy_zones, scenario.deploy_zones)


func test_add_places_inside_zone_on_free_cells() -> void:
	var scenario := _scenario()
	var state := _state(scenario)
	var result := SandboxArmyEditor.add_unit(scenario, state, _def(), 1, rules, _rng(7))
	assert_true(result.is_ok(), str(result.errors))
	var edited: BattleScenarioDef = result.value
	assert_eq(edited.placements.size(), 4)
	var added := edited.placements[3]
	assert_eq(added.side, 1)
	assert_eq(added.count, SandboxArmyEditor.DEFAULT_COUNT)
	assert_true(scenario.deploy_zones[0].contains_footprint(added.anchor, 1))
	assert_true(BattleFactory.from_scenario(edited, rules, 1).is_ok(), "zone rule and no overlap hold")
	assert_eq(scenario.placements.size(), 3, "the original scenario is unchanged")


func test_add_is_deterministic_for_a_seed() -> void:
	var scenario := _scenario()
	var state := _state(scenario)
	var a: BattleScenarioDef = SandboxArmyEditor.add_unit(scenario, state, _def(), 1, rules, _rng(3)).value
	var b: BattleScenarioDef = SandboxArmyEditor.add_unit(scenario, state, _def(), 1, rules, _rng(3)).value
	assert_eq(a.placements[3].anchor, b.placements[3].anchor)


func test_add_fails_when_zone_full() -> void:
	var scenario := _scenario([Vector2i(0, 0), Vector2i(1, 0)])
	var state := _state(scenario)
	var result := SandboxArmyEditor.add_unit(scenario, state, _def(), 1, rules, _rng(1))
	assert_false(result.is_ok())
	assert_eq(result.errors[0], "No room for Added in side 1's deploy zone.")


func test_remove_drops_placement() -> void:
	var scenario := _scenario()
	var state := _state(scenario)
	var result := SandboxArmyEditor.remove_unit(scenario, state, 1)
	assert_true(result.is_ok(), str(result.errors))
	var edited: BattleScenarioDef = result.value
	assert_eq(edited.placements.size(), 2)
	assert_eq(edited.placements[0].anchor, Vector2i(1, 0), "unit 2's placement is first now")
	assert_eq(scenario.placements.size(), 3, "the original scenario is unchanged")


func test_remove_last_unit_of_side_refused() -> void:
	var scenario := _scenario()
	var state := _state(scenario)
	var result := SandboxArmyEditor.remove_unit(scenario, state, 3)
	assert_false(result.is_ok())
	assert_eq(result.errors[0], "A side needs at least one unit.")


func test_remove_unknown_unit_refused() -> void:
	var scenario := _scenario()
	assert_false(SandboxArmyEditor.remove_unit(scenario, _state(scenario), 99).is_ok())
