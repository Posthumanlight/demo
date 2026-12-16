class_name MapCheck
extends RefCounted
## One rule a generated map must satisfy (procedural-battle-maps.md §6, §7). A check reads only the measured
## MapMetrics, the preset's constraints (through the context) and the context's zones and sites; it never
## measures anything itself. Each issue names the repair that answers it.


func evaluate(_metrics: MapMetrics, _ctx: MapGenContext) -> Array[MapIssue]:
	push_error("MapCheck.evaluate must be overridden")
	assert(false, "MapCheck.evaluate must be overridden")
	return []
