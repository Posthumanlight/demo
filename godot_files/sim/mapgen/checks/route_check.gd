class_name RouteCheck
extends MapCheck
## The number of distinct routes (§6.2): at least `min_routes` for size 1 and `min_routes_large` for the
## largest size (repair: add a lane), at most `max_routes` if set (repair: thicken the extra route's narrowest
## cross-section).


func evaluate(metrics: MapMetrics, ctx: MapGenContext) -> Array[MapIssue]:
	var out: Array[MapIssue] = []
	var constraints := ctx.preset.constraints_or_default()
	var none: Array[Vector2i] = []
	if metrics.routes_small < constraints.min_routes:
		out.append(MapIssue.create(&"routes", MapIssue.ADD_LANE, 1, none,
				"%d routes for size 1, need %d" % [metrics.routes_small, constraints.min_routes]))
	if metrics.routes_large < constraints.min_routes_large:
		out.append(MapIssue.create(&"routes", MapIssue.ADD_LANE, ctx.max_footprint(), none,
				"%d routes for size %d, need %d" % [metrics.routes_large, ctx.max_footprint(),
				constraints.min_routes_large]))
	if constraints.max_routes > 0 and metrics.routes_small > constraints.max_routes:
		var cells: Array[Vector2i] = []
		if metrics.route_choke_cells.size() > constraints.max_routes:
			cells = metrics.route_choke_cells[constraints.max_routes]
		out.append(MapIssue.create(&"routes", MapIssue.THICKEN, 1, cells,
				"%d routes for size 1, at most %d allowed" % [metrics.routes_small, constraints.max_routes]))
	return out
