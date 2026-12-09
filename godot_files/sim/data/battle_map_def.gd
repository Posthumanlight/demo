class_name BattleMapDef
extends Resource
## Static layout of a battle board (docs/design/combat-map.md §13).
## Cells store an index into `terrain_types`, row-major (index = y * width + x).
## There is no per-cell height: obstacle height comes from the terrain type.

@export var width: int = 0
@export var height: int = 0
@export var terrain_types: Array[TerrainDef] = []
@export var terrain := PackedByteArray()


static func create(p_width: int, p_height: int, p_types: Array[TerrainDef], p_terrain: PackedByteArray) -> BattleMapDef:
	var m := BattleMapDef.new()
	m.width = p_width
	m.height = p_height
	m.terrain_types = p_types.duplicate()
	m.terrain = p_terrain
	return m


func cell_count() -> int:
	return width * height


## Terrain of a cell. Assumes the map is valid and the cell is in bounds.
func terrain_at(cell: Vector2i) -> TerrainDef:
	return terrain_types[terrain[cell.y * width + cell.x]]


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if width < 1 or height < 1:
		errors.append("map size must be at least 1x1 (got %dx%d)" % [width, height])
	if terrain.size() != cell_count():
		errors.append("map has %d terrain cells, expected %d" % [terrain.size(), cell_count()])
	if terrain_types.is_empty():
		errors.append("map has no terrain types")
	for t in terrain_types:
		if t == null:
			errors.append("map has a null terrain type")
		else:
			errors.append_array(t.validate())
	for i in terrain.size():
		if terrain[i] >= terrain_types.size():
			errors.append("cell %d uses terrain index %d, palette has %d" % [i, terrain[i], terrain_types.size()])
			break
	return errors
