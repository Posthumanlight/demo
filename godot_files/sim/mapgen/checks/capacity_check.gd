class_name CapacityCheck
extends MapCheck
## Each deploy zone must hold its alliance (§6.6). Repair: deepen the zones.


func evaluate(metrics: MapMetrics, _ctx: MapGenContext) -> Array[MapIssue]:
	var out: Array[MapIssue] = []
	for slot in metrics.zone_capacity_ok.size():
		if not metrics.zone_capacity_ok[slot]:
			var none: Array[Vector2i] = []
			out.append(MapIssue.create(&"capacity", MapIssue.DEEPEN_ZONE, 0, none,
					"the deploy zone of slot %d cannot hold its army" % slot))
	return out
