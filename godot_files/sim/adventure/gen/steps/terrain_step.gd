class_name TerrainStep
extends WorldGenStep
## Paints every tile by its region's theme (strategic-map-generation.md §5.1): the base terrain, patches in exact
## percentages where each one's noise is highest, the roads, and one barrier terrain per stretch of blocked tiles.

const PATCH_SALT := 10
const NOISE_LATTICE := 8


func run(ctx: WorldGenContext) -> void:
	ctx.terrain = ctx.layer(0)
	var land: Array[PackedInt32Array] = []
	for i in ctx.region_plans.size():
		land.append(PackedInt32Array())
	_paint_barriers(ctx)
	for tile in ctx.terrain.size():
		if ctx.territory_of[tile] == WorldGenContext.NONE:
			continue
		if ctx.road[tile] == 1:
			ctx.terrain[tile] = _palette_index(ctx, AdventureRules.ROAD)
		else:
			land[ctx.region_of[tile]].append(tile)
	for i in ctx.region_plans.size():
		_paint_land(ctx, land[i], _theme(ctx, i))


## Each stretch is one thing. It gets the terrain of its region's theme that is furthest below its share (ties: id
## order). The map's edge isn't part of any region: it gets the most common barrier of the region beside it.
static func _paint_barriers(ctx: WorldGenContext) -> void:
	var stretches := BarrierStretches.find(ctx.size, ctx.territory_of, ctx.region_of)
	var owners := PackedInt32Array()
	var totals := PackedInt32Array()
	totals.resize(ctx.region_plans.size())
	for stretch in stretches:
		owners.append(BarrierStretches.region_of(stretch, ctx.region_of))
		totals[owners[-1]] += stretch.size()
	var painted: Array[Dictionary] = []
	for i in ctx.region_plans.size():
		painted.append({})
	for i in stretches.size():
		var done := painted[owners[i]]
		var shares := _theme(ctx, owners[i]).ridge
		var best := &""
		var best_missing := 0
		for id in _sorted_ids(shares):
			var missing: int = totals[owners[i]] * shares[id] - done.get(id, 0) * 100
			if best == &"" or missing > best_missing:
				best = id
				best_missing = missing
		done[best] = done.get(best, 0) + stretches[i].size()
		var barrier := _palette_index(ctx, best)
		for tile in stretches[i]:
			ctx.terrain[tile] = barrier
	var edge := _nearest_region(ctx)
	for tile in ctx.terrain.size():
		if ctx.region_of[tile] == WorldGenContext.NONE:
			ctx.terrain[tile] = _palette_index(ctx, _most_common(_theme(ctx, edge[tile]).ridge))


static func _theme(ctx: WorldGenContext, region: int) -> RegionThemeDef:
	return ctx.rules.theme(ctx.region_spec(region).theme)


## Everything gets the theme's base, then each patch terrain takes its share where its noise is highest.
static func _paint_land(ctx: WorldGenContext, tiles: PackedInt32Array, theme: RegionThemeDef) -> void:
	var base_index := _palette_index(ctx, theme.base)
	for tile in tiles:
		ctx.terrain[tile] = base_index
	var ids := _sorted_ids(theme.patches)
	for i in ids.size():
		var left := tiles.size() * theme.patches[ids[i]] / 100
		var patch := _palette_index(ctx, ids[i])
		for tile in WorldGenContext.by_noise(tiles, ctx.noise(PATCH_SALT + i, NOISE_LATTICE)):
			if left == 0:
				break
			if ctx.terrain[tile] == base_index:
				ctx.terrain[tile] = patch
				left -= 1


## The region layer, with the map's edge given to the region beside it.
static func _nearest_region(ctx: WorldGenContext) -> PackedByteArray:
	var out := ctx.region_of.duplicate()
	var inside := Rect2i(Vector2i.ZERO, ctx.size).grow(-ctx.tuning.frame)
	for tile in out.size():
		if out[tile] == WorldGenContext.NONE:
			var cell := ctx.cell_at(tile)
			var beside := cell.clamp(inside.position, inside.end - Vector2i.ONE)
			out[tile] = ctx.region_of[ctx.index(beside)]
	return out


static func _palette_index(ctx: WorldGenContext, id: StringName) -> int:
	if not ctx.terrain_ids.has(id):
		ctx.terrain_ids.append(id)
	return ctx.terrain_ids.find(id)


static func _sorted_ids(shares: Dictionary[StringName, int]) -> Array[StringName]:
	var ids := shares.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return ids


static func _most_common(shares: Dictionary[StringName, int]) -> StringName:
	var best := &""
	for id in _sorted_ids(shares):
		if best == &"" or shares[id] > shares[best]:
			best = id
	return best
