class_name MapMetrics
extends RefCounted
## What the generator measured about a map (procedural-battle-maps.md §6). Plain data, filled by the generator.

var connected: Dictionary[int, bool] = {}
var front_width := 0
var min_cut_cells: Array[Vector2i] = []
var routes_small := 0
var routes_large := 0
var route_choke_widths: Array[int] = []
## Each path is an Array[Vector2i].
var route_paths: Array = []
var open_pct := 0
var rough_pct := 0
var blocking_pct := 0
var max_sightline := 0
var contact_cost: Dictionary[int, Array] = {}
var contact_turns := 0
var objective_costs: Dictionary = {}
var site_reachable: Dictionary[int, bool] = {}
var exposure: Array[int] = []
var zone_capacity_ok: Array[bool] = []
var repairs: Array[String] = []
var attempts := 0
var used_fallback := false


## JSON-safe: Vector2i as [x, y], integer dictionary keys as strings, keys in sorted order.
func to_dict() -> Dictionary:
	return {
		"connected": _int_keyed(connected),
		"front_width": front_width,
		"min_cut_cells": _cells(min_cut_cells),
		"routes_small": routes_small,
		"routes_large": routes_large,
		"route_choke_widths": Array(route_choke_widths),
		"route_paths": _paths(),
		"open_pct": open_pct,
		"rough_pct": rough_pct,
		"blocking_pct": blocking_pct,
		"max_sightline": max_sightline,
		"contact_cost": _int_keyed(contact_cost),
		"contact_turns": contact_turns,
		"objective_costs": _json(objective_costs),
		"site_reachable": _int_keyed(site_reachable),
		"exposure": Array(exposure),
		"zone_capacity_ok": Array(zone_capacity_ok),
		"repairs": Array(repairs),
		"attempts": attempts,
		"used_fallback": used_fallback,
	}


func _paths() -> Array:
	var out: Array = []
	for p in route_paths:
		out.append(_cells(p))
	return out


static func _cells(cells: Array) -> Array:
	var out: Array = []
	for c in cells:
		out.append([c.x, c.y])
	return out


static func _int_keyed(d: Dictionary) -> Dictionary:
	var keys := d.keys()
	keys.sort()
	var out := {}
	for k in keys:
		out[str(k)] = _json(d[k])
	return out


## Converts nested values to JSON-safe ones; dictionary keys are stringified and sorted.
static func _json(v: Variant) -> Variant:
	if v is Vector2i:
		return [v.x, v.y]
	if v is Dictionary:
		var keys: Array = v.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
		var out := {}
		for k in keys:
			out[str(k)] = _json(v[k])
		return out
	if v is Array or v is PackedInt32Array:
		var out: Array = []
		for e in v:
			out.append(_json(e))
		return out
	if v is StringName:
		return String(v)
	return v
