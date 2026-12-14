class_name PointSymmetry
extends MapSymmetry
## 180 degree rotation: (x, y) -> (W-1-x, H-1-y). Default for 1v1.


func _transforms(cell: Vector2i, size: Vector2i) -> Array[Vector2i]:
	return [Vector2i(size.x - 1 - cell.x, size.y - 1 - cell.y)]
