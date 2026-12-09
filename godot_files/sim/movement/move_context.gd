class_name MoveContext
extends RefCounted
## What movement rules need to know about one move: the battle and the mover.
## Shared queries live here so individual rules stay one-liners (DRY).

var state: BattleState
var unit: BattleUnit


func _init(p_state: BattleState, p_unit: BattleUnit) -> void:
	state = p_state
	unit = p_unit


func grid() -> BattleGrid:
	return state.grid


func size() -> int:
	return unit.size()


## Another unit at the cell, or null. The mover itself never counts.
func other_unit_at(cell: Vector2i) -> BattleUnit:
	var id := state.occupancy.unit_at(cell)
	if id == OccupancyMap.EMPTY or id == unit.id:
		return null
	return state.unit(id)


func is_hostile_at(cell: Vector2i) -> bool:
	var other := other_unit_at(cell)
	return other != null and state.relations.is_hostile(unit.side, other.side)


func any_hostile(cells: Array[Vector2i]) -> bool:
	for cell in cells:
		if is_hostile_at(cell):
			return true
	return false


func all_passable(cells: Array[Vector2i]) -> bool:
	for cell in cells:
		if not state.grid.is_passable(cell):
			return false
	return true


func entered_cells(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	return Footprint.entered_cells(from, to, size())
