class_name WorldGenTuning
extends Resource
## Every number of the strategic map generator that is not in a template, theme or content profile
## (strategic-map-generation.md §2, §4, §6).

@export_group("Proportions")
## Walkable tiles of a control node's and a city's territory.
@export var node_tiles := 220
@export var city_tiles := 330
## Percent of the whole map that is walkable.
@export var open_pct := 70
## A map's side is a multiple of this, within the limits.
@export var size_step := 8
@export var min_size := 48
@export var max_size := 192
## Impassable tiles along every map edge.
@export var frame := 2
## How far a region's position may move, in percent of the map.
@export var jitter_pct := 4

@export_group("Borders")
## Territories of a region that touch along fewer tiles are never linked.
@export var min_contact := 5
## Chance of a possible link that the region doesn't need to stay connected.
@export var link_pct := 70

@export_group("Objects and guards")
## Random spots compared per object; the one farthest from other objects wins.
@export var spot_tries := 12
## Guard strength per level in a crossing.
@export var crossing_guard_base := 200
## Object guards: strength = level x (base + value / divisor).
@export var object_guard_base := 100
@export var object_guard_value_divisor := 10

@export_group("Checks")
@export var max_attempts := 8
## How far a territory may be from its target size, in percent.
@export var size_tolerance_pct := 20
## Allowed spread between start regions, in percent of the largest value.
@export var travel_tolerance_pct := 25
@export var tiles_tolerance_pct := 15
@export var value_tolerance_pct := 0


func territory_tiles(is_city: bool) -> int:
	return city_tiles if is_city else node_tiles


## Side of the square map that has `land` walkable tiles at `open_pct`: the nearest multiple of `size_step`, at least
## `min_size`. May exceed `max_size`; the template check refuses that.
func map_side(land: int) -> int:
	var tiles := land * 100 / open_pct
	var side := min_size
	while (2 * side + size_step) * (2 * side + size_step) <= 4 * tiles:
		side += size_step
	return side


func crossing_guard_strength(level: int) -> int:
	return level * crossing_guard_base


func object_guard_strength(level: int, value: int) -> int:
	return level * (object_guard_base + value / object_guard_value_divisor)


## Allowed spread of one of WorldMetrics.FIGURES.
func tolerance_pct(figure: StringName) -> int:
	match figure:
		&"tiles":
			return tiles_tolerance_pct
		&"value":
			return value_tolerance_pct
	return travel_tolerance_pct


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if node_tiles < 40 or city_tiles < 40:
		errors.append("tuning: territories need at least 40 tiles")
	if open_pct < 30 or open_pct > 90:
		errors.append("tuning: open_pct must be 30 to 90")
	if size_step < 1 or min_size < 16 or min_size > max_size or max_size > 255:
		errors.append("tuning: map sizes must satisfy 16 <= min_size <= max_size <= 255")
	if frame < 1:
		errors.append("tuning: frame must be >= 1")
	if max_attempts < 1 or spot_tries < 1 or object_guard_value_divisor < 1:
		errors.append("tuning: max_attempts, spot_tries and object_guard_value_divisor must be >= 1")
	return errors
