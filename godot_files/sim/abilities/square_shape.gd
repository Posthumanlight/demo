class_name SquareShape
extends AreaShape
## A `size`×`size` block whose top-left corner is the aimed cell (abilities.md §5.1). Row-major order;
## cells off the board are dropped.

@export var size: int = 1


func cells(state: BattleState, _user: BattleActor, target_cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in Footprint.cells(target_cell, size):
		if state.grid.in_bounds(cell):
			out.append(cell)
	return out


func validate(_stats: StatRegistry, _tags: TagRegistry) -> PackedStringArray:
	if size < 1:
		return PackedStringArray(["square size must be at least 1"])
	return PackedStringArray()
