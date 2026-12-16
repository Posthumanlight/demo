class_name BattleGrid
extends RefCounted
## Immutable terrain of a battle board. Built from a validated BattleMapDef.
## Passability and move cost multipliers are also kept per cell in packed arrays, because movement rules read
## them on every step (the terrain never changes during a battle).

var width: int
var height: int
var _terrain: Array[TerrainDef] = []
var _passable := PackedByteArray()
var _move_cost := PackedInt32Array()


func _init(map: BattleMapDef) -> void:
	width = map.width
	height = map.height
	var count := map.cell_count()
	_terrain.resize(count)
	_passable.resize(count)
	_move_cost.resize(count)
	for i in count:
		var terrain: TerrainDef = map.terrain_types[map.terrain[i]]
		_terrain[i] = terrain
		_passable[i] = 1 if terrain.passable else 0
		_move_cost[i] = terrain.move_cost_multiplier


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


## Obstacle height for line of sight (0 for passable terrain).
func obstacle_height_at(cell: Vector2i) -> int:
	return terrain_at(cell).height
