class_name CarveRepair
extends MapRepair
## Carve (procedural-battle-maps.md §7): for a size-`s` issue (s = issue.size, at least 1), the cheapest path in a
## *carve graph*, then every blocking cell under an s-wide brush along it becomes OPEN.
##
## - Ends: an objective-access issue (check `objective_access`) is carved from deploy zone 0 to its site tile
##   (`issue.cells[0]`); any other issue (connectivity) from zone 0 to zone 1. The orbit writes carve the image path too.
## - Graph: a node is a cell whose brush (the s×s square anchored at `cell - ((s-1)/2, (s-1)/2)`, like LaneStep's
##   brush and the probe's footprint) lies on the map. Sources are the nodes whose brush lies in zone 0 (any zone-0
##   node if there is none); targets are the nodes whose brush lies in zone 1, or covers the site tile. Entering a
##   node costs `10 + 40 * (blocking cells in its brush)` orthogonally (10 open, 50 for one wall when s = 1) and
##   x1.5 diagonally; 8 directions in GridMath.DIRECTIONS order; multi-source Dijkstra with FIFO ties (MinHeap),
##   sources row-major, so the result is deterministic.
## - Brush: every path cell, plus the two orthogonal corner cells of a diagonal step (so the unit never cuts a
##   corner), goes through `open_cell` (DEPLOY and OBJECTIVE untouched; FREE becomes LANE).
## A heuristic: the generator measures again.

const OPEN_COST := 10
const WALL_COST := 40


func apply(ctx: MapGenContext, issue: MapIssue) -> bool:
	var canvas := ctx.canvas
	var size := canvas.size
	var s := maxi(issue.size, 1)
	var weight := PackedInt32Array()
	weight.resize(size.x * size.y)
	weight.fill(-1)
	for cell in canvas.cells():
		if _brush_on_map(cell, s, size):
			weight[cell.y * size.x + cell.x] = OPEN_COST + WALL_COST * _walls_under(canvas, cell, s)
	var sources := _inside(ctx.zones[0], s, size)
	var is_target := PackedByteArray()
	is_target.resize(size.x * size.y)
	if issue.check == &"objective_access" and not issue.cells.is_empty():
		var tile := issue.cells[0]
		for cell in canvas.cells():
			var low := _low(cell, s)
			if weight[cell.y * size.x + cell.x] != -1 and tile.x >= low.x and tile.y >= low.y \
					and tile.x < low.x + s and tile.y < low.y + s:
				is_target[cell.y * size.x + cell.x] = 1
	else:
		for cell in _inside(ctx.zones[1], s, size):
			is_target[cell.y * size.x + cell.x] = 1
	var path := _cheapest(size, weight, sources, is_target)
	var changed := false
	for k in path.size():
		changed = _brush(canvas, path[k], s) or changed
		if k > 0 and path[k].x != path[k - 1].x and path[k].y != path[k - 1].y:
			changed = _brush(canvas, Vector2i(path[k].x, path[k - 1].y), s) or changed
			changed = _brush(canvas, Vector2i(path[k - 1].x, path[k].y), s) or changed
	return changed


static func _low(cell: Vector2i, s: int) -> Vector2i:
	return cell - Vector2i((s - 1) / 2, (s - 1) / 2)


static func _brush_on_map(cell: Vector2i, s: int, size: Vector2i) -> bool:
	var low := _low(cell, s)
	return low.x >= 0 and low.y >= 0 and low.x + s <= size.x and low.y + s <= size.y


static func _walls_under(canvas: MapCanvas, cell: Vector2i, s: int) -> int:
	var low := _low(cell, s)
	var n := 0
	for dy in s:
		for dx in s:
			if is_blocking(canvas.terrain_at(low + Vector2i(dx, dy))):
				n += 1
	return n


## The zone's cells whose brush lies inside the zone (all its cells with an on-map brush if none does),
## row-major as the zone lists them.
static func _inside(zone_cells: Array, s: int, size: Vector2i) -> Array[Vector2i]:
	var zone: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in zone_cells:
		zone[cell] = true
	var inside: Array[Vector2i] = []
	var on_map: Array[Vector2i] = []
	for cell: Vector2i in zone_cells:
		if not _brush_on_map(cell, s, size):
			continue
		on_map.append(cell)
		var low := _low(cell, s)
		var all_in := true
		for dy in s:
			for dx in s:
				if not zone.has(low + Vector2i(dx, dy)):
					all_in = false
		if all_in:
			inside.append(cell)
	return inside if not inside.is_empty() else on_map


## Multi-source Dijkstra on the carve graph; the path from a source to the first target reached (empty if none).
static func _cheapest(size: Vector2i, weight: PackedInt32Array, sources: Array[Vector2i],
		is_target: PackedByteArray) -> Array[Vector2i]:
	var n := size.x * size.y
	var best := PackedInt32Array()
	best.resize(n)
	best.fill(-1)
	var parent := PackedInt32Array()
	parent.resize(n)
	parent.fill(-1)
	var closed := PackedByteArray()
	closed.resize(n)
	var heap := MinHeap.new()
	for cell in sources:
		var i := cell.y * size.x + cell.x
		if weight[i] != -1 and best[i] == -1:
			best[i] = 0
			heap.push(0, i)
	var goal := -1
	while not heap.is_empty():
		var at: int = heap.pop()
		if closed[at] == 1:
			continue
		closed[at] = 1
		if is_target[at] == 1:
			goal = at
			break
		var from := Vector2i(at % size.x, at / size.x)
		for dir in GridMath.DIRECTIONS:
			var to := from + dir
			if to.x < 0 or to.y < 0 or to.x >= size.x or to.y >= size.y:
				continue
			var ti := to.y * size.x + to.x
			if weight[ti] == -1 or closed[ti] == 1:
				continue
			var step := weight[ti]
			if GridMath.is_diagonal(dir):
				step = step * 3 / 2
			var cost := best[at] + step
			if best[ti] == -1 or cost < best[ti]:
				best[ti] = cost
				parent[ti] = at
				heap.push(cost, ti)
	var out: Array[Vector2i] = []
	var ci := goal
	while ci != -1:
		out.append(Vector2i(ci % size.x, ci / size.x))
		ci = parent[ci]
	out.reverse()
	return out


static func _brush(canvas: MapCanvas, centre: Vector2i, s: int) -> bool:
	var low := _low(centre, s)
	var changed := false
	for dy in s:
		for dx in s:
			changed = open_cell(canvas, low + Vector2i(dx, dy)) or changed
	return changed
