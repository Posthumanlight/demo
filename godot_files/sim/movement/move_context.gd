class_name MoveContext
extends RefCounted
## What movement rules need to know about one move: the battle and the mover.
## Movement rules run on every step of every search, so the context keeps the grid and the footprint size at
## hand and remembers the last entered-cells result (several rules ask for the same step in a row).
## A context belongs to one search or one order validation, over a state that doesn't change meanwhile; rules
## may remember results per context (NoCornerCuttingRule does). Make a new context after the state changes.

var state: BattleState
var unit: BattleUnit
## Cached for the rules' hot path (read-only): the state's grid, the mover's footprint size, the largest
## anchor whose footprint stays on the board (BattleGrid.footprint_in_bounds ⇔ 0 <= anchor <= max_anchor), and
## whether any unit is on the board.
var board: BattleGrid
var unit_size: int
var max_anchor: Vector2i
var board_has_units: bool
var _has_memo := false
var _memo_from := Vector2i.ZERO
var _memo_to := Vector2i.ZERO
var _memo_cells: Array[Vector2i] = []
## Reused results for 1x1 movers (no allocation per step): one entered cell, or none.
var _one_cell: Array[Vector2i] = [Vector2i.ZERO]
var _no_cells: Array[Vector2i] = []


func _init(p_state: BattleState, p_unit: BattleUnit) -> void:
	state = p_state
	unit = p_unit
	board = state.grid
	unit_size = unit.size()
	max_anchor = Vector2i(board.width - unit_size, board.height - unit_size)
	board_has_units = not state.occupancy.is_empty()


func grid() -> BattleGrid:
	return board


func size() -> int:
	return unit_size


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
	var occupancy := state.occupancy
	for cell in cells:
		var id := occupancy.unit_at(cell)
		if id != OccupancyMap.EMPTY and id != unit.id and is_hostile_at(cell):
			return true
	return false


func all_passable(cells: Array[Vector2i]) -> bool:
	return board.all_passable(cells)


## Footprint.entered_cells for this mover. The result is shared and reused: read it right away, don't modify
## it, and don't keep it past the next entered_cells call on this context.
func entered_cells(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	if _has_memo and from == _memo_from and to == _memo_to:
		return _memo_cells
	if unit_size == 1:  # Footprint.entered_cells for 1x1, inlined (hot path)
		if to != from:
			_one_cell[0] = to
			_memo_cells = _one_cell
		else:
			_memo_cells = _no_cells
	else:
		_memo_cells = Footprint.entered_cells(from, to, unit_size)
	_memo_from = from
	_memo_to = to
	_has_memo = true
	return _memo_cells
