class_name OccupancyMap
extends RefCounted
## Which unit occupies which cell. The only writer of the occupancy index.

const EMPTY := -1

var _cells: Dictionary[Vector2i, int] = {}


func unit_at(cell: Vector2i) -> int:
	return _cells.get(cell, EMPTY)


## True if no cell is occupied.
func is_empty() -> bool:
	return _cells.is_empty()


## True if no unit other than `ignore_id` occupies any of the cells.
func are_free(cells: Array[Vector2i], ignore_id: int = EMPTY) -> bool:
	for cell in cells:
		var occupant := unit_at(cell)
		if occupant != EMPTY and occupant != ignore_id:
			return false
	return true


func place(unit: BattleUnit) -> void:
	for cell in unit.cells():
		_cells[cell] = unit.id


func remove(unit: BattleUnit) -> void:
	for cell in unit.cells():
		if _cells.get(cell, EMPTY) == unit.id:
			_cells.erase(cell)


## Moves the unit (updating its anchor) and re-indexes its cells.
func move(unit: BattleUnit, new_anchor: Vector2i) -> void:
	remove(unit)
	unit.anchor = new_anchor
	place(unit)
