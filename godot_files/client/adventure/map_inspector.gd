class_name MapInspector
extends RefCounted
## What a tile of the adventure map holds, in the player's words: one line per fact, the first one is the title.


## Empty outside the map.
static func describe(map: AdventureMapDef, rules: AdventureRules, cell: Vector2i) -> PackedStringArray:
	if not map.in_bounds(cell):
		return PackedStringArray()
	var lines := PackedStringArray()
	var guard := map.guard_at(cell)
	var item := map.object_at(cell, rules)
	if guard != null:
		lines.append_array(_guard_lines(map, rules, guard))
	elif item != null:
		lines.append_array(_object_lines(map, rules, item))
	else:
		lines.append(rules.terrain(map.terrain_id_at(cell)).display_name)
	var link := _crossing_at(map, cell)
	if link != null:
		lines.append("Crossing from %s to %s" % [_region(map, link.a).name, _region(map, link.b).name])
		if guard == null and link.guard_id != 0:
			lines.append(_guarded_by(map, rules, map.guard(link.guard_id)))
	var territory := map.territory_at(cell)
	if territory == AdventureMapDef.NO_TERRITORY:
		lines.append("Impassable")
	else:
		lines.append("Territory %s, %s" % [AdventureMapAscii.territory_name(territory), _region(map, territory).name])
	return lines


static func _guard_lines(map: AdventureMapDef, rules: AdventureRules, guard: AdventureGuard) -> PackedStringArray:
	var lines := PackedStringArray(["Guard", ArmyText.guard(map, rules, guard), "Strength %d" % guard.strength])
	if guard.object_id != 0:
		lines.append("Guards: %s" % rules.object_def(map.object(guard.object_id).def_id).display_name)
	return lines


static func _guarded_by(map: AdventureMapDef, rules: AdventureRules, guard: AdventureGuard) -> String:
	return "Guarded: %s (strength %d)" % [ArmyText.guard(map, rules, guard), guard.strength]


static func _object_lines(map: AdventureMapDef, rules: AdventureRules, item: AdventureObject) -> PackedStringArray:
	var def := rules.object_def(item.def_id)
	var lines := PackedStringArray([def.display_name])
	if def.description != "":
		lines.append(def.description)
	lines.append_array(def.describe())
	for guard in map.guards:
		if guard.object_id == item.id:
			lines.append(_guarded_by(map, rules, guard))
	return lines


static func _crossing_at(map: AdventureMapDef, cell: Vector2i) -> TerritoryLink:
	for link in map.links:
		if link.cells.has(cell):
			return link
	return null


static func _region(map: AdventureMapDef, territory: int) -> AdventureRegion:
	return map.regions[map.territories[territory].region]
