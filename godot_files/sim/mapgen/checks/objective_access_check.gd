class_name ObjectiveAccessCheck
extends MapCheck
## Every objective site must be reachable by every unit size from both zones (§6.5). Repair: carve to it.


func evaluate(metrics: MapMetrics, ctx: MapGenContext) -> Array[MapIssue]:
	var out: Array[MapIssue] = []
	var sites := metrics.site_reachable.keys()
	sites.sort()
	for i: int in sites:
		if metrics.site_reachable[i]:
			continue
		var s: int = metrics.site_blocked_size.get(i, 1)
		var cells: Array[Vector2i] = []
		if i < ctx.sites.size():
			cells.append(ctx.sites[i].cell)
		out.append(MapIssue.create(&"objective_access", MapIssue.CARVE, s, cells,
				"site %d cannot be reached by size %d" % [i, s]))
	return out
