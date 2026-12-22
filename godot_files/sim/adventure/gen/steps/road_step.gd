class_name RoadStep
extends WorldGenStep
## Joins the nodes with roads: along a tree of open links inside each region (nearest nodes first) and through every
## crossing. The other open links get a trail: a way that must stay walkable but isn't a road.

const NOISE_SALT := 3
const NOISE_LATTICE := 6
## Cost factors: roads prefer existing roads; noise (0..3) makes them wind.
const ROAD_COST := 1
const LAND_COST := 3
const NOISE_DIVISOR := 256


func run(ctx: WorldGenContext) -> void:
	var noise := ctx.noise(NOISE_SALT, NOISE_LATTICE)
	var tiles := ctx.tiles_by_territory()
	var tree := _nearest_tree(ctx)
	for is_road: bool in [true, false]:
		for i in ctx.links.size():
			var link := ctx.links[i]
			if (link.is_crossing() or tree.has(i)) != is_road:
				continue
			var path := _path(ctx, link, tiles, noise)
			if path.is_empty():
				ctx.fail("no way between the nodes of %s and %s" % [
						AdventureMapAscii.territory_name(link.a), AdventureMapAscii.territory_name(link.b)])
				return
			for cell in path:
				(ctx.road if is_road else ctx.trail)[ctx.index(cell)] = 1
	# Crossings are for passing through and for their guard; nothing else may be placed there.
	for link in ctx.links:
		for cell in link.cells:
			ctx.occupied[ctx.index(cell)] = 1


## Indices of the open links that join each region's nodes with the least distance.
static func _nearest_tree(ctx: WorldGenContext) -> Dictionary[int, bool]:
	var order: Array[int] = []
	var distance := PackedInt32Array()
	for i in ctx.links.size():
		var link := ctx.links[i]
		var between := ctx.entrance_of(ctx.territory_plans[link.a].node) - ctx.entrance_of(ctx.territory_plans[link.b].node)
		distance.append(between.length_squared())
		if not link.is_crossing():
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return distance[a] < distance[b] or (distance[a] == distance[b] and a < b))
	var group := PackedInt32Array(range(ctx.territory_plans.size()))
	var tree: Dictionary[int, bool] = {}
	for i in order:
		var kept := group[ctx.links[i].a]
		var merged := group[ctx.links[i].b]
		if kept == merged:
			continue
		tree[i] = true
		for territory in group.size():
			if group[territory] == merged:
				group[territory] = kept
	return tree


## Cheapest way between the two nodes that stays inside their two territories, so it uses this very link.
static func _path(ctx: WorldGenContext, link: TerritoryLink, tiles: Array[PackedInt32Array],
		noise: PackedInt32Array) -> Array[Vector2i]:
	var enter := PackedInt32Array()
	enter.resize(ctx.territory_of.size())
	for territory: int in [link.a, link.b]:
		for tile in tiles[territory]:
			if ctx.occupied[tile] == 0:
				enter[tile] = ROAD_COST if ctx.road[tile] == 1 else LAND_COST + noise[tile] / NOISE_DIVISOR
	var from := ctx.index(ctx.entrance_of(ctx.territory_plans[link.a].node))
	var field := TileSearch.run(ctx.size, enter, PackedInt32Array([from]))
	return field.path_to(ctx.entrance_of(ctx.territory_plans[link.b].node))
