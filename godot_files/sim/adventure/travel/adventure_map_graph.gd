class_name AdventureMapGraph
extends RefCounted
## The territory graph as the tiles make it: which territories touch (adventure-map.md §4). The map's declared links
## must be exactly these.


## Pairs (a, b), a < b, of territories where an army can step from one to the other, sorted.
static func touching_pairs(map: AdventureMapDef, rules: AdventureRules) -> Array[Vector2i]:
	var pairs := contacts(map.size, walkable_owner(map, AdventureTravel.enter_costs(map, rules))).keys()
	pairs.sort()
	return pairs


## Each touching pair (a, b), a < b, with the first tile (row-major) where they touch. `owner`: territory index per
## tile, NO_TERRITORY = not walkable.
static func contacts(size: Vector2i, owner: PackedByteArray) -> Dictionary[Vector2i, Vector2i]:
	var out: Dictionary[Vector2i, Vector2i] = {}
	for y in size.y:
		for x in size.x:
			var own := owner[y * size.x + x]
			if own == AdventureMapDef.NO_TERRITORY:
				continue
			# The other four directions were checked from the tiles before this one.
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
				var nx := x + step.x
				var ny := y + step.y
				if nx < 0 or nx >= size.x or ny >= size.y:
					continue
				var other := owner[ny * size.x + nx]
				if other == own or other == AdventureMapDef.NO_TERRITORY:
					continue
				var pair := Vector2i(mini(own, other), maxi(own, other))
				if not out.has(pair):
					out[pair] = Vector2i(x, y)
	return out


## The territory each tile lies nearest to, for walkable tiles their own; NO_TERRITORY if there is no land at all.
static func nearest_territory(size: Vector2i, territory: PackedByteArray) -> PackedByteArray:
	var owned := PackedInt32Array()
	for tile in territory.size():
		if territory[tile] != AdventureMapDef.NO_TERRITORY:
			owned.append(tile)
	var everywhere := PackedInt32Array()
	everywhere.resize(territory.size())
	everywhere.fill(1)
	var source := TileSearch.run(size, everywhere, owned).source
	var out := territory.duplicate()
	for tile in out.size():
		if source[tile] != TileField.UNREACHED:
			out[tile] = territory[owned[source[tile]]]
	return out


## The territory layer with NO_TERRITORY wherever `costs` says no army can stand.
static func walkable_owner(map: AdventureMapDef, costs: PackedInt32Array) -> PackedByteArray:
	var out := map.territory.duplicate()
	for i in out.size():
		if costs[i] == TileSearch.BLOCKED:
			out[i] = AdventureMapDef.NO_TERRITORY
	return out
