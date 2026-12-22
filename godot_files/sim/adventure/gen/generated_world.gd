class_name GeneratedWorld
extends RefCounted
## What the generator hands out: the map, and how good it is.

var map: AdventureMapDef
var metrics: WorldMetrics


static func create(p_map: AdventureMapDef, p_metrics: WorldMetrics) -> GeneratedWorld:
	var out := new()
	out.map = p_map
	out.metrics = p_metrics
	return out
