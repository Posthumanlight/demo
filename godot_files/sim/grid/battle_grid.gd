class_name BattleGrid
extends RefCounted
## Immutable terrain of a battle board. Built from a validated BattleMapDef.

var width: int
var height: int
var _terrain: Array[TerrainDef] = []


func _init(map: BattleMapDef) -> void:
	width = map.width
	height = map.height
	_terrain.resize(map.cell_count())
	for i in map.cell_count():
		_terrain[i] = map.terrain_types[map.terrain[i]]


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
	return in_bounds(cell) and terrain_at(cell).passable


## Obstacle height for line of sight (0 for passable terrain).
func obstacle_height_at(cell: Vector2i) -> int:
	return terrain_at(cell).height
