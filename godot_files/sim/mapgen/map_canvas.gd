class_name MapCanvas
extends RefCounted
## The generator's working map (procedural-battle-maps.md §4.1, §5.2): a role layer and a terrain-role layer,
## row-major. Every write goes to the cell's whole orbit, so the canvas is symmetric at all times.

const LEGEND := ".,wW~" # indexed by TerrainRole

var size: Vector2i:
	get:
		return _size
var symmetry: MapSymmetry:
	get:
		return _symmetry

var _size: Vector2i
var _symmetry: MapSymmetry
var _roles := PackedByteArray()
var _terrain := PackedByteArray()


func _init(p_size: Vector2i, p_symmetry: MapSymmetry) -> void:
	_size = p_size
	_symmetry = p_symmetry
	_roles.resize(p_size.x * p_size.y)
	_terrain.resize(p_size.x * p_size.y)


## Terrain layer from ASCII rows (legend `.`, `,`, `w`, `W`, `~`), roles FREE. Copies rows as given: no orbit
## writes, so the rows decide the symmetry. For tests and fixtures.
static func from_ascii(rows: PackedStringArray, p_symmetry: MapSymmetry) -> MapCanvas:
	var canvas := MapCanvas.new(Vector2i(rows[0].length(), rows.size()), p_symmetry)
	for y in rows.size():
		for x in rows[y].length():
			canvas._terrain[y * canvas._size.x + x] = maxi(LEGEND.find(rows[y][x]), 0)
	return canvas


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < _size.x and cell.y < _size.y


func role_at(cell: Vector2i) -> int:
	return _roles[cell.y * _size.x + cell.x]


func terrain_at(cell: Vector2i) -> int:
	return _terrain[cell.y * _size.x + cell.x]


func write_role(cell: Vector2i, role: int) -> void:
	for img in _symmetry.images(cell, _size):
		_roles[img.y * _size.x + img.x] = role


func write_terrain(cell: Vector2i, terrain_role: int) -> void:
	for img in _symmetry.images(cell, _size):
		_terrain[img.y * _size.x + img.x] = terrain_role


## Protected cells never take blocking terrain from fill (§5.4).
func is_protected(cell: Vector2i) -> bool:
	var role := role_at(cell)
	return role == CellRole.DEPLOY or role == CellRole.OBJECTIVE or role == CellRole.LANE \
			or role == CellRole.KEEP_OPEN


## Every cell, row-major.
func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in _size.y:
		for x in _size.x:
			out.append(Vector2i(x, y))
	return out


## One cell per orbit (its lowest row-major cell), row-major.
func representatives() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in cells():
		if _symmetry.representative(cell, _size) == cell:
			out.append(cell)
	return out


func to_ascii() -> PackedStringArray:
	var rows := PackedStringArray()
	for y in _size.y:
		var row := ""
		for x in _size.x:
			row += LEGEND[_terrain[y * _size.x + x]]
		rows.append(row)
	return rows


## Builds the battle map. The palette holds only the used terrains, in order of first appearance (row-major),
## like AsciiMapParser.
func to_map_def(biome: MapGenBiome) -> BattleMapDef:
	var palette: Array[TerrainDef] = []
	var cells_out := PackedByteArray()
	for i in _terrain.size():
		var def := biome.terrain_for(_terrain[i])
		var index := palette.find(def)
		if index == -1:
			palette.append(def)
			index = palette.size() - 1
		cells_out.append(index)
	return BattleMapDef.create(_size.x, _size.y, palette, cells_out)
