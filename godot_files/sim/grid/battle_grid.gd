class_name BattleGrid
extends RefCounted
## Immutable terrain of a battle board. Built from a validated BattleMapDef.
## Passability, move cost multipliers and sight are also kept per cell in packed arrays, because movement and
## line-of-sight rules read them on every step (the terrain never changes during a battle).

var width: int
var height: int
var _terrain: Array[TerrainDef] = []
var _passable := PackedByteArray()
var _move_cost := PackedInt32Array()
var _sight := PackedByteArray()


func _init(map: BattleMapDef) -> void:
	width = map.width
	height = map.height
	var count := map.cell_count()
	_terrain.resize(count)
	_passable.resize(count)
	_move_cost.resize(count)
	_sight.resize(count)
	for i in count:
		var terrain: TerrainDef = map.terrain_types[map.terrain[i]]
		_terrain[i] = terrain
		_passable[i] = 1 if terrain.passable else 0
		_move_cost[i] = terrain.move_cost_multiplier
		_sight[i] = terrain.sight


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func footprint_in_bounds(anchor: Vector2i, size: int) -> bool:
	return anchor.x >= 0 and anchor.y >= 0 and anchor.x + size <= width and anchor.y + size <= height


func index_of(cell: Vector2i) -> int:
	return cell.y * width + cell.x


## Terrain of an in-bounds cell.
func terrain_at(cell: Vector2i) -> TerrainDef:
	return _terrain[index_of(cell)]


## True if the cell is on the board and its terrain is passable.
func is_passable(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height \
		and _passable[cell.y * width + cell.x] == 1


## True if every cell is on the board and passable (is_passable for each).
func all_passable(cells: Array[Vector2i]) -> bool:
	for cell in cells:
		if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height \
				or _passable[cell.y * width + cell.x] == 0:
			return false
	return true


## The highest move_cost_multiplier among in-bounds cells (0 for no cells).
func max_move_cost(cells: Array[Vector2i]) -> int:
	var highest := 0
	for cell in cells:
		highest = maxi(highest, _move_cost[cell.y * width + cell.x])
	return highest


## True if the cell's terrain blocks a line of sight passing through it. Off the board: false.
func blocks_sight(cell: Vector2i) -> bool:
	return in_bounds(cell) and _sight[cell.y * width + cell.x] == TerrainDef.Sight.BLOCKS


## True if the cell's terrain conceals units standing fully on such cells (forest). Off the board: false.
func conceals(cell: Vector2i) -> bool:
	return in_bounds(cell) and _sight[cell.y * width + cell.x] == TerrainDef.Sight.CONCEALS
