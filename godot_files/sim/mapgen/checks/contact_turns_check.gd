class_name ContactTurnsCheck
extends MapCheck
## The turns until the armies meet must lie in `contact_turns` (§6.4); (0, 0) means no check. No repair
## shortens or lengthens a map: reroll.


func evaluate(metrics: MapMetrics, ctx: MapGenContext) -> Array[MapIssue]:
	var out: Array[MapIssue] = []
	var allowed := ctx.preset.constraints_or_default().contact_turns
	if allowed == Vector2i.ZERO:
		return out
	if metrics.contact_turns < allowed.x or metrics.contact_turns > allowed.y:
		var none: Array[Vector2i] = []
		out.append(MapIssue.create(&"contact_turns", MapIssue.REROLL, 1, none,
				"contact in %d turns, need %d..%d" % [metrics.contact_turns, allowed.x, allowed.y]))
	return out
