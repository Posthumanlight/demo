class_name MirrorSymmetry
extends MapSymmetry
## Mirror across the vertical axis: (x, y) -> (W-1-x, y).


func _transforms(cell: Vector2i, size: Vector2i) -> Array[Vector2i]:
	return [Vector2i(size.x - 1 - cell.x, cell.y)]
