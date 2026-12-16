class_name FrontWidthCheck
extends MapCheck
## The map's narrowest cross-section (the min cut between the zones) must be at least `min_front_width` (§6.2).
## Repair: widen at the min-cut cells.


func evaluate(metrics: MapMetrics, ctx: MapGenContext) -> Array[MapIssue]:
	var out: Array[MapIssue] = []
	var minimum := ctx.preset.constraints_or_default().min_front_width
	if metrics.front_width < minimum:
		out.append(MapIssue.create(&"front_width", MapIssue.WIDEN, 1, metrics.min_cut_cells,
				"front width %d, need at least %d" % [metrics.front_width, minimum]))
	return out
