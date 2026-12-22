class_name WorldMetrics
extends RefCounted
## How big and how fair a map is (strategic-map-generation.md §6). Made by WorldMeasurer from a finished map; the
## generator adds how it got there.

## What is measured per start region: travel cost from its home to its 3 nearest control nodes, to its nearest crossing
## and to the nearest other home; its walkable tiles; the value of its objects.
const FIGURES: Array[StringName] = [&"nodes", &"crossing", &"enemy", &"tiles", &"value"]

## Tiles of each territory, those under objects included.
var territory_tiles := PackedInt32Array()
## Per start region in the order of the player slots: figure -> number.
var starts: Array[Dictionary] = []
## Figure -> (largest - smallest) in percent of the largest.
var spreads: Dictionary[StringName, int] = {}
## Whether every spread is within its tolerance.
var within_tolerance := false
## Filled by the generator: how many attempts it made, and what was wrong with those that weren't good enough.
var attempts := 0
var rejections := PackedStringArray()


## Computes the spreads from `starts`.
func compare(tuning: WorldGenTuning) -> void:
	spreads = {}
	for figure in FIGURES:
		var smallest := 1 << 60
		var largest := 0
		for start in starts:
			smallest = mini(smallest, start[figure])
			largest = maxi(largest, start[figure])
		spreads[figure] = (largest - smallest) * 100 / largest if largest > 0 else 0
	within_tolerance = worst_excess(tuning) == 0


## By how many percent points the worst spread is over its tolerance; 0 = fair.
func worst_excess(tuning: WorldGenTuning) -> int:
	var worst := 0
	for figure in spreads:
		worst = maxi(worst, spreads[figure] - tuning.tolerance_pct(figure))
	return worst


## The spreads over their tolerance, e.g. "crossing 31 % (at most 25 %)"; empty = fair.
func excess_text(tuning: WorldGenTuning) -> String:
	var parts := PackedStringArray()
	for figure in FIGURES:
		if spreads.get(figure, 0) > tuning.tolerance_pct(figure):
			parts.append("%s %d %% (at most %d %%)" % [figure, spreads[figure], tuning.tolerance_pct(figure)])
	return ", ".join(parts)


## Every spread, e.g. "nodes 12 %, crossing 31 %, …".
func spread_text() -> String:
	var parts := PackedStringArray()
	for figure in FIGURES:
		parts.append("%s %d %%" % [figure, spreads.get(figure, 0)])
	return ", ".join(parts)


func to_dict() -> Dictionary:
	return {"starts": starts, "spreads": spreads, "within_tolerance": within_tolerance, "attempts": attempts,
			"rejections": rejections, "territory_tiles": territory_tiles}
