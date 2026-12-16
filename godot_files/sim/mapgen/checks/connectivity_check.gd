class_name ConnectivityCheck
extends MapCheck
## Every unit size must get from each deploy zone to the other (§6.1). Repair: carve.


func evaluate(metrics: MapMetrics, ctx: MapGenContext) -> Array[MapIssue]:
	var out: Array[MapIssue] = []
	var sizes := metrics.connected.keys()
	sizes.sort()
	for s: int in sizes:
		if metrics.connected[s]:
			continue
		var ends: Array[Vector2i] = []
		for zone: Array[Vector2i] in ctx.zones:
			if not zone.is_empty():
				ends.append(zone[0])
		out.append(MapIssue.create(&"connectivity", MapIssue.CARVE, s, ends,
				"size %d cannot cross from one deploy zone to the other" % s))
	return out
