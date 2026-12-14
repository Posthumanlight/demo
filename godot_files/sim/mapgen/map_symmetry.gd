class_name MapSymmetry
extends RefCounted
## A symmetry group of the map (procedural-battle-maps.md §4.1). Subclasses only list the images of a cell
## (`_transforms`); orbits and representatives are derived here once. A new group is one small class.


## The cell's images under the group's non-identity elements (duplicates and the cell itself are fine).
func _transforms(_cell: Vector2i, _size: Vector2i) -> Array[Vector2i]:
	push_error("MapSymmetry._transforms must be overridden")
	assert(false, "MapSymmetry._transforms must be overridden")
	return []


## The orbit: the cell and all its images, deduplicated, ascending row-major.
func images(cell: Vector2i, size: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = [cell]
	for img in _transforms(cell, size):
		if not out.has(img):
			out.append(img)
	out.sort_custom(_row_major_less)
	return out


## The orbit's lowest row-major cell.
func representative(cell: Vector2i, size: Vector2i) -> Vector2i:
	return images(cell, size)[0]


## The deploy slot that is the image of `slot` (two slots: west and east).
func slot_image(slot: int) -> int:
	return 1 - slot


static func _row_major_less(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y or (a.y == b.y and a.x < b.x)
