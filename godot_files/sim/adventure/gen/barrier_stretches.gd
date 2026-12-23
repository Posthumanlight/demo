class_name BarrierStretches
extends RefCounted
## Divides blocked land into stretches that can each be painted as one thing: a mountain range, a lake, a forest
## (strategic-map-generation.md §5.1). A stretch is a connected group of blocked tiles that separates the same two
## territories, or lies inside one.

## Smaller groups join their largest neighbour.
const MIN_TILES := 5
const NONE := AdventureMapDef.NO_TERRITORY


## Tiles (row-major) per stretch, the largest stretch first (ties: the one with the lowest first tile). Tiles without a
## region (the map's edge) are left out. `territory_of`: NONE = blocked.
static func find(size: Vector2i, territory_of: PackedByteArray, region_of: PackedByteArray) -> Array[PackedInt32Array]:
	var keys := _keys(size, territory_of, region_of)
	var group_of := PackedInt32Array()
	group_of.resize(keys.size())
	group_of.fill(-1)
	var groups: Array[PackedInt32Array] = []
	for tile in keys.size():
		if keys[tile] >= 0 and group_of[tile] < 0:
			groups.append(_flood(size, keys, group_of, tile, groups.size()))
	_join_small(size, groups, group_of)
	var out: Array[PackedInt32Array] = []
	for group in groups:
		if not group.is_empty():
			group.sort()
			out.append(group)
	out.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool:
		return a.size() > b.size() or (a.size() == b.size() and a[0] < b[0]))
	return out


## The region holding most of the stretch's tiles (ties: the lowest).
static func region_of(stretch: PackedInt32Array, regions: PackedByteArray) -> int:
	var counts: Dictionary[int, int] = {}
	for tile in stretch:
		counts[regions[tile]] = counts.get(regions[tile], 0) + 1
	var best := -1
	for region in counts:
		if best < 0 or counts[region] > counts[best] or (counts[region] == counts[best] and region < best):
			best = region
	return best


## Per blocked tile the pair of territories it separates (lower * 256 + higher; twice the same one inside a territory),
## -1 for every other tile. A tile counts to its nearest territory; the other one is the lowest different territory that
## a tile next to it counts to.
static func _keys(size: Vector2i, territory_of: PackedByteArray, regions: PackedByteArray) -> PackedInt32Array:
	var nearest := AdventureMapGraph.nearest_territory(size, territory_of)
	var keys := PackedInt32Array()
	keys.resize(nearest.size())
	keys.fill(-1)
	for tile in nearest.size():
		if territory_of[tile] != NONE or regions[tile] == NONE:
			continue
		var own := nearest[tile]
		var other := NONE
		for next in _around(size, tile):
			if nearest[next] != own:
				other = mini(other, nearest[next])
		if other == NONE:
			other = own
		keys[tile] = mini(own, other) * 256 + maxi(own, other)
	return keys


## The tiles connected to `start` with the same key; marks them as `group`.
static func _flood(size: Vector2i, keys: PackedInt32Array, group_of: PackedInt32Array, start: int,
		group: int) -> PackedInt32Array:
	var tiles := PackedInt32Array([start])
	group_of[start] = group
	var at := 0
	while at < tiles.size():
		for next in _around(size, tiles[at]):
			if keys[next] == keys[start] and group_of[next] < 0:
				group_of[next] = group
				tiles.append(next)
		at += 1
	return tiles


## Empties every group under MIN_TILES that has a neighbour into the largest one (ties: the first found).
static func _join_small(size: Vector2i, groups: Array[PackedInt32Array], group_of: PackedInt32Array) -> void:
	for i in groups.size():
		if groups[i].size() >= MIN_TILES:
			continue
		var target := -1
		for tile in groups[i]:
			for next in _around(size, tile):
				var other := group_of[next]
				if other < 0 or other == i:
					continue
				if target < 0 or groups[other].size() > groups[target].size() \
						or (groups[other].size() == groups[target].size() and other < target):
					target = other
		if target < 0:
			continue
		for tile in groups[i]:
			group_of[tile] = target
		groups[target].append_array(groups[i])
		groups[i] = PackedInt32Array()


## The up to 8 tiles next to one, row-major.
static func _around(size: Vector2i, tile: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x := tile % size.x
	var y := tile / size.x
	for ny in range(maxi(y - 1, 0), mini(y + 2, size.y)):
		for nx in range(maxi(x - 1, 0), mini(x + 2, size.x)):
			if nx != x or ny != y:
				out.append(ny * size.x + nx)
	return out
