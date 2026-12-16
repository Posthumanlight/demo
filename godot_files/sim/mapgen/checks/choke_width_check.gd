class_name ChokeWidthCheck
extends MapCheck
## Each counted route's narrowest cross-section must lie in `choke_width` (§6.2); (0, 0) means no check.
## Too narrow: widen. Too wide: thicken.


func evaluate(metrics: MapMetrics, ctx: MapGenContext) -> Array[MapIssue]:
	var out: Array[MapIssue] = []
	var constraints := ctx.preset.constraints_or_default()
	var range_ := constraints.choke_width
	if range_ == Vector2i.ZERO:
		return out
	var counted := metrics.route_choke_widths.size()
	if constraints.max_routes > 0:
		counted = mini(counted, constraints.max_routes)
	for i in counted:
		var width := metrics.route_choke_widths[i]
		var cells: Array[Vector2i] = []
		if i < metrics.route_choke_cells.size():
			cells = metrics.route_choke_cells[i]
		if width < range_.x:
			out.append(MapIssue.create(&"choke_width", MapIssue.WIDEN, 1, cells,
					"route %d chokes to %d, need at least %d" % [i, width, range_.x]))
		elif width > range_.y:
			out.append(MapIssue.create(&"choke_width", MapIssue.THICKEN, 1, cells,
					"route %d is %d wide at its narrowest, at most %d allowed" % [i, width, range_.y]))
	return out
