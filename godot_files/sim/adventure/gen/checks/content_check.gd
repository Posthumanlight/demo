class_name ContentCheck
extends WorldCheck
## Every territory holds what its region's content profile asks for.

const NAMES: Dictionary[MapObjectDef.Category, String] = {
	MapObjectDef.Category.SITE: "resource sites",
	MapObjectDef.Category.BUILDING: "buildings",
	MapObjectDef.Category.PICKUP: "pickups",
}


func problems(map: AdventureMapDef, _metrics: WorldMetrics, _template: WorldTemplate,
		rules: AdventureRules) -> PackedStringArray:
	var held: Array[Array] = []
	for i in map.territories.size():
		held.append([])
	for item in map.objects:
		held[item.territory].append(rules.object_def(item.def_id))
	var out := PackedStringArray()
	for i in map.territories.size():
		var name := AdventureMapAscii.territory_name(i)
		var is_city := rules.object_def(map.node_of(i).def_id).category == MapObjectDef.Category.CITY
		var part := rules.content(map.regions[map.territories[i].region].content).for_territory(is_city)
		for category in NAMES:
			var count := held[i].filter(func(def: MapObjectDef) -> bool: return def.category == category).size()
			var limits := part.count_range(category)
			if count < limits.x or count > limits.y:
				out.append("territory %s has %d %s, expected %s" % [name, count, NAMES[category],
						str(limits.x) if limits.x == limits.y else "%d to %d" % [limits.x, limits.y]])
		for id in part.required:
			if not held[i].has(rules.object_def(id)):
				out.append("territory %s needs a %s" % [name, id])
	return out
