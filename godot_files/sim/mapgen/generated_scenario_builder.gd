class_name GeneratedScenarioBuilder
extends RefCounted
## Turns a template scenario's armies plus a GeneratedBattleMap into a playable scenario
## (docs/design/procedural-battle-maps.md §3.2, combat-map.md §13). Statics only.
## - `request_for` reads the template's alliances and unit footprints into a MapGenRequest.
## - `build` keeps the template's units (side, count, order), commanders, alliances and objective setup, and
##   re-anchors every stack inside its alliance's deploy zone with DeployPacker. Sites become the generated tiles.


## Alliances as BattleFactory builds relations (template alliances plus a singleton per other side, ordered by
## smallest side). M9 needs exactly two; `MapGenRequest.validate` reports any other count.
static func request_for(template: BattleScenarioDef, preset: MapGenPreset, biome: MapGenBiome, seed_value: int,
		rules: RulesData, size_class: int = MapSizeClass.AUTO) -> MapGenRequest:
	var footprints: Dictionary[int, PackedInt32Array] = {}
	for placement in template.placements:
		if placement == null or placement.unit == null:
			continue
		var type_result := rules.unit_types.get_type(placement.unit)
		if not type_result.is_ok():
			continue
		var edges: PackedInt32Array = footprints.get(placement.side, PackedInt32Array())
		edges.append((type_result.value as UnitType).size)
		footprints[placement.side] = edges
	return MapGenRequest.for_armies(preset, biome, _alliances_of(template), footprints, seed_value, size_class)


## Value: a BattleScenarioDef. The template is not changed. Placements come out in the TEMPLATE's order (packing
## is per zone, then each anchor goes back to its template index), so unit ids and turn tie-breaks match the template.
static func build(template: BattleScenarioDef, generated: GeneratedBattleMap, rules: RulesData) -> SimResult:
	if template == null or generated == null or generated.map == null:
		return SimResult.fail(PackedStringArray(["no template or generated map"]))
	if rules == null:
		return SimResult.fail(PackedStringArray(["no rules data"]))
	var alliances := _alliances_of(template)
	var zones: Array[DeployZone] = []
	for z in generated.deploy_zones:
		var cells: Array[Vector2i] = []
		cells.assign(z["cells"])
		zones.append(DeployZone.create(z["sides"], cells))
	if zones.size() != alliances.size():
		return SimResult.fail(PackedStringArray(["generated map has %d deploy zones for %d alliances" % [
				zones.size(), alliances.size()]]))

	var passable := func(cell: Vector2i) -> bool: return generated.map.terrain_at(cell).passable
	var by_template_index: Dictionary = {}
	var errors := PackedStringArray()
	for slot in zones.size():
		var zone_sides := zones[slot].sides
		var indices: Array[int] = []  # template placement indices of this zone, sides ascending then template order
		var sorted_sides := zone_sides.duplicate()
		sorted_sides.sort()
		for side in sorted_sides:
			for i in template.placements.size():
				if template.placements[i] != null and template.placements[i].side == side:
					indices.append(i)
		var sizes: Array[int] = []
		for i in indices:
			var type_result := rules.unit_types.get_type(template.placements[i].unit)
			if not type_result.is_ok():
				return SimResult.fail(type_result.errors)
			sizes.append((type_result.value as UnitType).size)
		# Slot 0 (W) fills east-facing columns first, y ascending; slot 1 is its image: x ascending, and under
		# POINT symmetry y descending too, so a mirrored army lands on mirrored anchors (§3.2).
		var y_desc := slot == 1 and generated.symmetry == MapGenPreset.Symmetry.POINT
		var anchors := DeployPacker.pack(zones[slot].cells, passable, sizes, slot == 0, y_desc)
		if anchors.size() != indices.size():
			errors.append("the armies of sides %s do not fit in deploy zone %d" % [sorted_sides, slot])
			continue
		for k in indices.size():
			var source := template.placements[indices[k]]
			by_template_index[indices[k]] = UnitPlacement.create(source.unit, source.side, anchors[k], source.count)
	if not errors.is_empty():
		return SimResult.fail(errors)
	var placements: Array[UnitPlacement] = []
	var template_indices: Array = by_template_index.keys()
	template_indices.sort()
	for i in template_indices:
		placements.append(by_template_index[i])

	var objectives: ObjectiveSetup = null
	if template.objectives != null:
		objectives = template.objectives.duplicate() as ObjectiveSetup
		var sites: Array[ObjectiveSite] = []
		for i in generated.sites.size():
			var letter := String.chr(65 + i)
			sites.append(ObjectiveSite.create(StringName(letter), generated.sites[i].cell, "Site %s" % letter))
		objectives.sites = sites
	var scenario := BattleScenarioDef.create(generated.map, placements, template.alliances, template.commanders,
		objectives, zones)
	return SimResult.ok(scenario)


static func _alliances_of(template: BattleScenarioDef) -> Array[PackedInt32Array]:
	var seen: Dictionary[int, bool] = {}
	for placement in template.placements:
		if placement != null:
			seen[placement.side] = true
	for commander_placement in template.commanders:
		if commander_placement != null:
			seen[commander_placement.side] = true
	for group in template.alliances:
		for side in group:
			seen[side] = true
	var sides := PackedInt32Array(seen.keys())
	return SideRelations.new(sides, template.alliances).alliances()
