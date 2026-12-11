class_name SingleShape
extends AreaShape
## Just the aimed cell (abilities.md §5.1).


func cells(state: BattleState, _user: BattleActor, target_cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if state.grid.in_bounds(target_cell):
		out.append(target_cell)
	return out
