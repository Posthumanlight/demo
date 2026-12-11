class_name BattleFactory
extends RefCounted
## Turns a BattleScenarioDef into a live BattleState, validating the data first.


## Returns SimResult with a BattleState value. Unit ids are 1, 2, 3... in placement order.
## `random_seed` seeds the battle's random generator (chosen by the server; fixed in tests).
static func from_scenario(scenario: BattleScenarioDef, rules: RulesData, random_seed: int) -> SimResult:
	if scenario == null or scenario.map == null:
		return SimResult.fail(PackedStringArray(["scenario has no map"]))
	if rules == null:
		return SimResult.fail(PackedStringArray(["no rules data"]))
	var errors := scenario.map.validate()
	errors.append_array(SideRelations.validate_alliances(scenario.alliances))
	if not errors.is_empty():
		return SimResult.fail(errors)

	var grid := BattleGrid.new(scenario.map)
	var state := BattleState.new(grid, SideRelations.new(_collect_sides(scenario), scenario.alliances), rules,
		BattleRandom.new(random_seed))
	for i in scenario.placements.size():
		var placement := scenario.placements[i]
		var type_result := _unit_type(rules, placement, i)
		if not type_result.is_ok():
			errors.append_array(type_result.errors)
			continue
		var type: UnitType = type_result.value
		var placement_errors := _validate_placement(state, placement, type, i)
		if not placement_errors.is_empty():
			errors.append_array(placement_errors)
			continue
		state.add_unit(BattleUnit.create(i + 1, type, placement.side, placement.anchor, placement.count, rules.stats, rules.tags))
	if not errors.is_empty():
		return SimResult.fail(errors)
	return SimResult.ok(state)


static func _collect_sides(scenario: BattleScenarioDef) -> PackedInt32Array:
	var seen: Dictionary[int, bool] = {}
	for placement in scenario.placements:
		if placement != null:
			seen[placement.side] = true
	for group in scenario.alliances:
		for side in group:
			seen[side] = true
	return PackedInt32Array(seen.keys())


static func _unit_type(rules: RulesData, placement: UnitPlacement, index: int) -> SimResult:
	if placement == null or placement.unit == null:
		return SimResult.fail(PackedStringArray(["placement %d has no unit" % index]))
	return rules.unit_types.get_type(placement.unit)


static func _validate_placement(state: BattleState, placement: UnitPlacement, type: UnitType,
		index: int) -> PackedStringArray:
	var label := "placement %d" % index
	if placement.count < 1:
		return PackedStringArray(["%s has count %d" % [label, placement.count]])
	if not state.grid.footprint_in_bounds(placement.anchor, type.size):
		return PackedStringArray(["%s at %s is out of bounds" % [label, placement.anchor]])
	var cells := Footprint.cells(placement.anchor, type.size)
	for cell in cells:
		if not state.grid.is_passable(cell):
			return PackedStringArray(["%s stands on impassable terrain at %s" % [label, cell]])
	if not state.occupancy.are_free(cells):
		return PackedStringArray(["%s overlaps another unit" % label])
	return PackedStringArray()
