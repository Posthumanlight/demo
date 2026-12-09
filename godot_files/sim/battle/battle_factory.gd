class_name BattleFactory
extends RefCounted
## Turns a BattleScenarioDef into a live BattleState, validating the data first.


## Returns SimResult with a BattleState value. Unit ids are 1, 2, 3... in placement order.
static func from_scenario(scenario: BattleScenarioDef) -> SimResult:
	if scenario == null or scenario.map == null:
		return SimResult.fail(PackedStringArray(["scenario has no map"]))
	var errors := scenario.map.validate()
	errors.append_array(SideRelations.validate_alliances(scenario.alliances))
	if not errors.is_empty():
		return SimResult.fail(errors)

	var grid := BattleGrid.new(scenario.map)
	var state := BattleState.new(grid, SideRelations.new(_collect_sides(scenario), scenario.alliances))
	for i in scenario.placements.size():
		var placement := scenario.placements[i]
		var unit_errors := _validate_placement(state, placement, i)
		if not unit_errors.is_empty():
			errors.append_array(unit_errors)
			continue
		state.add_unit(BattleUnit.new(i + 1, placement.unit, placement.side, placement.anchor))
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


static func _validate_placement(state: BattleState, placement: UnitPlacement, index: int) -> PackedStringArray:
	var label := "placement %d" % index
	if placement == null or placement.unit == null:
		return PackedStringArray(["%s has no unit" % label])
	var errors := placement.unit.validate()
	if not errors.is_empty():
		return errors
	var size := placement.unit.footprint_size
	if not state.grid.footprint_in_bounds(placement.anchor, size):
		return PackedStringArray(["%s at %s is out of bounds" % [label, placement.anchor]])
	var cells := Footprint.cells(placement.anchor, size)
	for cell in cells:
		if not state.grid.is_passable(cell):
			return PackedStringArray(["%s stands on impassable terrain at %s" % [label, cell]])
	if not state.occupancy.are_free(cells):
		return PackedStringArray(["%s overlaps another unit" % label])
	return PackedStringArray()
