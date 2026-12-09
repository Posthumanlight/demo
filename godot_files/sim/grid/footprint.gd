class_name Footprint
extends RefCounted
## Geometry of square NxN unit footprints. The anchor is the top-left cell
## (docs/design/combat-map.md §4). All results are in row-major order.


static func cells(anchor: Vector2i, size: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy in size:
		for dx in size:
			out.append(anchor + Vector2i(dx, dy))
	return out


static func contains(anchor: Vector2i, size: int, cell: Vector2i) -> bool:
	return cell.x >= anchor.x and cell.y >= anchor.y \
		and cell.x < anchor.x + size and cell.y < anchor.y + size


## Cells covered at `to` that were not covered at `from`.
static func entered_cells(from: Vector2i, to: Vector2i, size: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in cells(to, size):
		if not contains(from, size, cell):
			out.append(cell)
	return out


## The cells directly around the footprint (diagonals included), not clipped to any board.
static func ring(anchor: Vector2i, size: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in cells(anchor - Vector2i.ONE, size + 2):
		if not contains(anchor, size, cell):
			out.append(cell)
	return out


## For a diagonal step from `from` in `dir`, the two orthogonal "corner" anchors
## the footprint would brush past: [from + (dx, 0), from + (0, dy)].
static func corner_anchors(from: Vector2i, dir: Vector2i) -> Array[Vector2i]:
	return [from + Vector2i(dir.x, 0), from + Vector2i(0, dir.y)]
