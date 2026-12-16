class_name ShapeCheck
extends MapCheck
## The open / rough / blocking shares and the longest centre sightline must meet the preset (§6.4). Repair for
## every one: re-threshold the free cells (a 0 sightline limit means none).


func evaluate(metrics: MapMetrics, ctx: MapGenContext) -> Array[MapIssue]:
	var out: Array[MapIssue] = []
	var c := ctx.preset.constraints_or_default()
	_range(out, "open", metrics.open_pct, c.open_pct)
	_range(out, "rough", metrics.rough_pct, c.rough_pct)
	_range(out, "blocking", metrics.blocking_pct, c.blocking_pct)
	if c.max_sightline > 0 and metrics.max_sightline > c.max_sightline:
		out.append(_issue("sightline %d is longer than %d" % [metrics.max_sightline, c.max_sightline]))
	return out


func _range(out: Array[MapIssue], label: String, value: int, allowed: Vector2i) -> void:
	if value < allowed.x or value > allowed.y:
		out.append(_issue("%s share %d%% is outside %d..%d%%" % [label, value, allowed.x, allowed.y]))


func _issue(message: String) -> MapIssue:
	var none: Array[Vector2i] = []
	return MapIssue.create(&"shape", MapIssue.RETHRESHOLD, 0, none, message)
