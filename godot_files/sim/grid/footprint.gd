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


## Union of the footprints at `anchors`, each cell once in first-seen order, leaving out cells in `exclude`.
static func union(anchors: Array[Vector2i], size: int, exclude: Array[Vector2i] = []) -> Array[Vector2i]:
	var seen: Dictionary[Vector2i, bool] = {}
	for cell in exclude:
		seen[cell] = true
	var out: Array[Vector2i] = []
	for anchor in anchors:
		for cell in cells(anchor, size):
			if not seen.has(cell):
				seen[cell] = true
				out.append(cell)
	return out


## Cells covered at `to` that were not covered at `from` (row-major). A movement hot path, so it is computed
## directly rather than via cells() / contains().
static func entered_cells(from: Vector2i, to: Vector2i, size: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if size == 1:
		if to != from:
			out.append(to)
		return out
	var from_x_end := from.x + size
	var from_y_end := from.y + size
	for y in range(to.y, to.y + size):
		var row_overlaps := y >= from.y and y < from_y_end
		for x in range(to.x, to.x + size):
			if not (row_overlaps and x >= from.x and x < from_x_end):
				out.append(Vector2i(x, y))
	return out


## The cells directly around the footprint (diagonals included), not clipped to any board.
static func ring(anchor: Vector2i, size: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in cells(anchor - Vector2i.ONE, size + 2):
		if not contains(anchor, size, cell):
			out.append(cell)
	return out


## Distance in tiles between two footprints: the smallest GridMath.distance over all cell pairs
## (attacks-and-damage.md §2). 0 if they overlap, 1 if adjacent (diagonals included).
static func distance(a_anchor: Vector2i, a_size: int, b_anchor: Vector2i, b_size: int) -> int:
	var gap := Vector2i(
		_axis_gap(a_anchor.x, a_size, b_anchor.x, b_size),
		_axis_gap(a_anchor.y, a_size, b_anchor.y, b_size))
	return GridMath.distance(gap)


## For a diagonal step from `from` in `dir`, the two orthogonal "corner" anchors
## the footprint would brush past: [from + (dx, 0), from + (0, dy)].
static func corner_anchors(from: Vector2i, dir: Vector2i) -> Array[Vector2i]:
	return [from + Vector2i(dir.x, 0), from + Vector2i(0, dir.y)]


## Offset between two [start, start + size) intervals along one axis (0 if they overlap).
static func _axis_gap(a: int, a_size: int, b: int, b_size: int) -> int:
	return maxi(0, maxi(b - (a + a_size - 1), a - (b + b_size - 1)))
