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
## The preset's symmetry (zone 1 is zone 0's image under it); auto-deploy mirrors the packing order with it.
var symmetry: MapGenPreset.Symmetry = MapGenPreset.Symmetry.POINT


## The map as ASCII rows for previews and golden tests: terrain by its properties (`.` open, `,` rough —
## passable with a cost multiplier above 1, `w` low obstacle — impassable, height 1, `W` high obstacle —
## impassable, height >= 2, `~` water — impassable, height 0), then deploy zones overlaid as `1` / `2` (slot 0 /
## slot 1) and site tiles as `A`, `B`, … (in `sites` order, which is row-major). Biome-independent: it reads the
## TerrainDefs, not their ids.
func preview_rows() -> PackedStringArray:
	var rows := PackedStringArray()
	if map == null:
		return rows
	var chars: Array[Array] = []
	for y in map.height:
		var row: Array[String] = []
		for x in map.width:
			row.append(_terrain_char(map.terrain_at(Vector2i(x, y))))
		chars.append(row)
	for slot in deploy_zones.size():
		for cell: Vector2i in deploy_zones[slot]["cells"]:
			chars[cell.y][cell.x] = str(slot + 1)
	for i in sites.size():
		var cell := sites[i].cell
		chars[cell.y][cell.x] = String.chr(65 + i)
	for row in chars:
		rows.append("".join(PackedStringArray(row)))
	return rows


static func _terrain_char(t: TerrainDef) -> String:
	if t.passable:
		return "," if t.move_cost_multiplier > 1 else "."
	if t.height >= 2:
		return "W"
	return "w" if t.height == 1 else "~"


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
		"symmetry": symmetry,
	}
