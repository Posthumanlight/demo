class_name AdventureMapAscii
extends RefCounted
## Text pictures of an adventure map, for tools, tests and docs (legend: docs/strategic design/README.md).

const LAND := "."
const BLOCKED := "^"
const ROAD := "="
const CROSSING := "x"
const NODE := "N"
const NODE_ENTRANCE := "e"
const OBJECT := "$"
const VISIT_TILE := "v"
const GUARD := "g"
## Territory letters, repeated from the start after the 52nd.
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"


## Terrain, roads, crossings, objects and guards.
static func feature_rows(map: AdventureMapDef, rules: AdventureRules) -> PackedStringArray:
	var marks: Array[String] = []
	for terrain_index in map.terrain:
		var id := map.terrain_ids[terrain_index]
		var terrain := rules.terrain(id)
		if terrain == null or not terrain.passable:
			marks.append(BLOCKED)
		else:
			marks.append(ROAD if id == AdventureRules.ROAD else LAND)
	for link in map.links:
		for cell in link.cells:
			_mark(marks, map, cell, CROSSING)
	for item in map.objects:
		var def := rules.object_def(item.def_id)
		if def == null:
			continue
		_mark(marks, map, def.entrance_cell(item.anchor), NODE_ENTRANCE if def.is_node() else VISIT_TILE)
		for cell in def.footprint(item.anchor):
			_mark(marks, map, cell, NODE if def.is_node() else OBJECT)
	for item in map.guards:
		_mark(marks, map, item.cell, GUARD)
	return _rows(marks, map.size)


## Which territory owns each tile.
static func territory_rows(map: AdventureMapDef) -> PackedStringArray:
	var marks: Array[String] = []
	for owner in map.territory:
		marks.append(BLOCKED if owner == AdventureMapDef.NO_TERRITORY else LETTERS[owner % LETTERS.length()])
	return _rows(marks, map.size)


## Name for messages: its letter, or its number after the 52nd; "nobody" for NO_TERRITORY.
static func territory_name(territory: int) -> String:
	if territory == AdventureMapDef.NO_TERRITORY:
		return "nobody"
	return LETTERS[territory] if territory < LETTERS.length() else "#%d" % territory


static func _mark(marks: Array[String], map: AdventureMapDef, cell: Vector2i, mark: String) -> void:
	if map.in_bounds(cell):
		marks[map.index(cell)] = mark


static func _rows(marks: Array[String], size: Vector2i) -> PackedStringArray:
	var rows := PackedStringArray()
	for y in size.y:
		rows.append("".join(marks.slice(y * size.x, (y + 1) * size.x)))
	return rows
