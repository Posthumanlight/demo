class_name AdventureTravel
extends RefCounted
## The one place that decides which tiles of the adventure map an army can enter and what they cost. Feed the result to
## TileSearch.


## Per tile the cost factor of entering it; TileSearch.BLOCKED on impassable terrain and under solid objects. The tiles
## around `guards` cost `zone_factor` times as much, blocked by default: where an army can go without a fight.
static func enter_costs(map: AdventureMapDef, rules: AdventureRules, guards: Array[AdventureGuard] = [],
		zone_factor := TileSearch.BLOCKED) -> PackedInt32Array:
	var palette := PackedInt32Array()
	for id in map.terrain_ids:
		var terrain := rules.terrain(id)
		palette.append(TileSearch.BLOCKED if terrain == null else terrain.enter_cost())
	var out := PackedInt32Array()
	out.resize(map.terrain.size())
	for i in map.terrain.size():
		out[i] = palette[map.terrain[i]]
	for item in map.objects:
		var def := rules.object_def(item.def_id)
		if def != null and def.is_solid():
			for cell in def.footprint(item.anchor):
				if map.in_bounds(cell):
					out[map.index(cell)] = TileSearch.BLOCKED
	multiply_zones(out, map, guards, zone_factor)
	return out


## Makes the tiles around `guards` `factor` times as dear, each of them once.
static func multiply_zones(costs: PackedInt32Array, map: AdventureMapDef, guards: Array[AdventureGuard],
		factor: int) -> void:
	var zone: Dictionary[Vector2i, bool] = {}
	for guard in guards:
		for cell in guard_zone(guard):
			if map.in_bounds(cell):
				zone[cell] = true
	for cell in zone:
		costs[map.index(cell)] *= factor


## The tiles on which an army is in contact with a guard: its own and the 8 around it.
static func guard_zone(guard: AdventureGuard) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			out.append(guard.cell + Vector2i(x, y))
	return out
