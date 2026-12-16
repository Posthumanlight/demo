class_name AddLaneRepair
extends MapRepair
## Add lane (procedural-battle-maps.md §7): carves one more lane with LaneStep's own routine
## (`LaneStep.carve_lane`, orbit writes, so its image lane comes too), straight across from zone 0's inner column
## to zone 1's, on the row farthest from the existing routes:
## - candidate rows: those where the lane brush (`max_footprint + lanes.width_extra`) fits on the map;
## - a row's distance: the smallest `|y - c.y|` over the cells c of `ctx.metrics.route_paths` (the latest
##   measurement; `ctx.lanes` if not measured) and their images, outside the zones; the largest wins, ties to the
##   row nearest the centre row, then the lower row.
## Crossings take the brush width. carve_lane writes roles only, so every cell whose role it changed, and every
## blocking cell of the new path, is opened (`open_cell`). One lane per measurement
## (`MapRepair.first_use_of_metrics`): RouteCheck's second issue in a round (size 1 and the largest size) would
## pick its row from the same stale routes, so it is answered with "no change".

var _lanes: LaneStep


func _init(lanes: LaneStep) -> void:
	_lanes = lanes


func apply(ctx: MapGenContext, _issue: MapIssue) -> bool:
	if not first_use_of_metrics(ctx, &"add_lane"):
		return false
	var canvas := ctx.canvas
	var size := canvas.size
	var width := ctx.max_footprint() + ctx.preset.lanes_or_default().width_extra
	var depth := ctx.zone_depth()
	var row := _farthest_row(ctx, width)
	if row < 0 or depth <= 0:
		return false
	var roles_before := PackedByteArray()
	for cell in canvas.cells():
		roles_before.append(canvas.role_at(cell))
	var path := _lanes.carve_lane(ctx, Vector2i(depth - 1, row), Vector2i(size.x - depth, row), width)
	var changed := false
	var cells := canvas.cells()
	for i in cells.size():
		if canvas.role_at(cells[i]) != roles_before[i]:
			changed = open_cell(canvas, cells[i]) or changed
	for cell in path:
		changed = open_cell(canvas, cell) or changed
	return changed


func _farthest_row(ctx: MapGenContext, width: int) -> int:
	var canvas := ctx.canvas
	var size := canvas.size
	var in_zone: Dictionary[Vector2i, bool] = {}
	for zone: Array in ctx.zones:
		for cell: Vector2i in zone:
			in_zone[cell] = true
	var routes: Array = ctx.metrics.route_paths if ctx.metrics != null else ctx.lanes
	var rows_used: Dictionary[int, bool] = {}
	for path: Array in routes:
		for cell: Vector2i in path:
			if in_zone.has(cell):
				continue
			for img in canvas.symmetry.images(cell, size):
				rows_used[img.y] = true
	var centre := (size.y - 1) / 2
	var best := -1
	var best_distance := -1
	for y in size.y:
		if y - (width - 1) / 2 < 0 or y + width / 2 >= size.y:
			continue
		var distance := size.y
		for used: int in rows_used:
			distance = mini(distance, absi(y - used))
		if distance > best_distance or (distance == best_distance and absi(y - centre) < absi(best - centre)):
			best = y
			best_distance = distance
	return best
