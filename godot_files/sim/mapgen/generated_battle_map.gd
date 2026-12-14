class_name GeneratedBattleMap
extends RefCounted
## What the generator returns: the map plus the zones and sites placed on it and what was measured.

var map: BattleMapDef
## Per alliance slot (slot 0 = W): {"sides": PackedInt32Array, "cells": Array[Vector2i]}.
var deploy_zones: Array = []
## Row-major by tile.
var sites: Array[GeneratedSite] = []
var metrics: MapMetrics
var seed := 0
var attempt := 0
var generator_version := 1
var preset_id: StringName = &""
var used_fallback := false


## Plain, JSON-safe data for golden and determinism comparisons.
func to_dict() -> Dictionary:
	var terrain: Array = []
	var width := 0
	var height := 0
	if map != null:
		width = map.width
		height = map.height
		for i in map.terrain.size():
			terrain.append(String(map.terrain_types[map.terrain[i]].id))
	var zones: Array = []
	for z in deploy_zones:
		var sides: Array = []
		for s in z["sides"]:
			sides.append(s)
		var cells: Array = []
		for c in z["cells"]:
			cells.append([c.x, c.y])
		zones.append({"sides": sides, "cells": cells})
	var site_dicts: Array = []
	for s in sites:
		site_dicts.append(s.to_dict())
	return {
		"width": width,
		"height": height,
		"terrain": terrain,
		"deploy_zones": zones,
		"sites": site_dicts,
		"metrics": metrics.to_dict() if metrics != null else {},
		"seed": seed,
		"attempt": attempt,
		"generator_version": generator_version,
		"preset_id": String(preset_id),
		"used_fallback": used_fallback,
	}
