class_name StartPlaces
extends RefCounted
## Where the players of an adventure map start (docs/strategic design/heroes.md §4). Every list is in the order of the
## player slots.


## Region indices.
static func regions(map: AdventureMapDef) -> PackedInt32Array:
	var by_slot: Dictionary[int, int] = {}
	for i in map.regions.size():
		if map.regions[i].start_slot > 0:
			by_slot[map.regions[i].start_slot] = i
	var slots := by_slot.keys()
	slots.sort()
	var out := PackedInt32Array()
	for slot: int in slots:
		out.append(by_slot[slot])
	return out


## The node a player starts at: the region's first city, or its first control node without one.
static func node(map: AdventureMapDef, rules: AdventureRules, region: int) -> AdventureObject:
	var first: AdventureObject = null
	for i in map.territories.size():
		if map.territories[i].region != region:
			continue
		var found := map.node_of(i)
		if rules.object_def(found.def_id).category == MapObjectDef.Category.CITY:
			return found
		if first == null:
			first = found
	return first


## The visit tiles of these nodes: where the first heroes stand.
static func cells(map: AdventureMapDef, rules: AdventureRules) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for region in regions(map):
		var start := node(map, rules, region)
		out.append(rules.object_def(start.def_id).entrance_cell(start.anchor))
	return out
