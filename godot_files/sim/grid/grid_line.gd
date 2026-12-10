class_name GridLine
extends RefCounted
## Supercover lines between cell centres, in integer math (docs/design/attacks-and-damage.md §3.2).
## Used by line of sight. The result is symmetric: trace(a, b) and trace(b, a) cover the same cells.


## Cells a line crosses. Where the line passes exactly through a cell corner, the two cells diagonal
## to that corner (beside the line) are listed as a pair in `corners`, not in `cells`.
class Trace:
	## Every cell the line passes through, from start to end, endpoints included.
	var cells: Array[Vector2i] = []
	## Pairs [cell_a, cell_b] touched only at an exact corner crossing.
	var corners: Array[Array] = []


## Traces the line from the centre of `from` to the centre of `to`.
static func trace(from: Vector2i, to: Vector2i) -> Trace:
	var out := Trace.new()
	var nx := absi(to.x - from.x)
	var ny := absi(to.y - from.y)
	var sx := signi(to.x - from.x)
	var sy := signi(to.y - from.y)
	var p := from
	out.cells.append(p)
	var ix := 0
	var iy := 0
	while ix < nx or iy < ny:
		# Compares when the line next crosses a vertical vs a horizontal cell boundary
		# ((1 + 2ix) / 2nx vs (1 + 2iy) / 2ny, cross-multiplied). 0 = both at once: a corner.
		var decision := (1 + 2 * ix) * ny - (1 + 2 * iy) * nx
		if decision == 0:
			out.corners.append([p + Vector2i(sx, 0), p + Vector2i(0, sy)])
			p += Vector2i(sx, sy)
			ix += 1
			iy += 1
		elif decision < 0:
			p.x += sx
			ix += 1
		else:
			p.y += sy
			iy += 1
		out.cells.append(p)
	return out
