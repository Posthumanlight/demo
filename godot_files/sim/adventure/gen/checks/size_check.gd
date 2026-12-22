class_name SizeCheck
extends WorldCheck
## Every territory has about its target size.


func problems(map: AdventureMapDef, metrics: WorldMetrics, _template: WorldTemplate,
		rules: AdventureRules) -> PackedStringArray:
	var out := PackedStringArray()
	for i in map.territories.size():
		var is_city := rules.object_def(map.node_of(i).def_id).category == MapObjectDef.Category.CITY
		var target := rules.tuning.territory_tiles(is_city)
		var tiles := metrics.territory_tiles[i]
		if absi(tiles - target) * 100 > target * rules.tuning.size_tolerance_pct:
			out.append("territory %s has %d walkable tiles, expected about %d"
					% [AdventureMapAscii.territory_name(i), tiles, target])
	return out
