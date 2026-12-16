class_name DeployPacker
extends RefCounted
## Packs square footprints into a deploy zone (docs/design/procedural-battle-maps.md §3.2, §6.6). Used by the
## capacity check and by auto-deploy, so both agree on what fits. Greedy and deterministic:
## - stacks are placed largest first, then by input index;
## - each takes the first free anchor in zone order: front columns first (x descending when the zone faces
##   east, `front_x_desc`; ascending otherwise), then y ascending (descending with `y_desc`);
## - a footprint must lie inside the zone, on cells `passable` accepts, without overlapping a placed one.
## Packing a zone's point image with both orders flipped gives the image anchors of the same army (auto-deploy
## under POINT symmetry, §3.2); flipping only `front_x_desc` gives the mirror image (MIRROR).


## Anchors in the input order of `sizes`, or [] if some stack doesn't fit (or a size is below 1).
## `passable` is a Callable(cell: Vector2i) -> bool.
static func pack(zone: Array[Vector2i], passable: Callable, sizes: Array[int], front_x_desc: bool,
		y_desc: bool = false) -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	var zone_set: Dictionary[Vector2i, bool] = {}
	for cell in zone:
		zone_set[cell] = true
	var candidates: Array[Vector2i] = []
	candidates.assign(zone_set.keys())
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.x != b.x:
			return a.x > b.x if front_x_desc else a.x < b.x
		return a.y > b.y if y_desc else a.y < b.y)
	var order: Array[int] = []
	for i in sizes.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return sizes[a] > sizes[b] or (sizes[a] == sizes[b] and a < b))

	var used: Dictionary[Vector2i, bool] = {}
	var placed: Array[Vector2i] = []
	placed.resize(sizes.size())
	for index in order:
		var size := sizes[index]
		if size < 1:
			return none
		var found := false
		for anchor in candidates:
			if _can_place(anchor, size, zone_set, passable, used):
				for cell in Footprint.cells(anchor, size):
					used[cell] = true
				placed[index] = anchor
				found = true
				break
		if not found:
			return none
	return placed


## True if one `size`×`size` footprint fits in the zone.
static func fits(zone: Array[Vector2i], passable: Callable, size: int) -> bool:
	var sizes: Array[int] = [size]
	return not pack(zone, passable, sizes, true).is_empty()


static func _can_place(anchor: Vector2i, size: int, zone_set: Dictionary[Vector2i, bool], passable: Callable,
		used: Dictionary[Vector2i, bool]) -> bool:
	for cell in Footprint.cells(anchor, size):
		if not zone_set.has(cell) or used.has(cell) or not passable.call(cell):
			return false
	return true
