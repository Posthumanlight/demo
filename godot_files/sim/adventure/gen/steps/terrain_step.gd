class_name TerrainStep
extends WorldGenStep
## Paints every tile by its region's theme (strategic-map-generation.md §5.1): the base terrain, patches and ridge terrain
## in exact percentages where each one's noise is highest, and the roads.

const PATCH_SALT := 10
const RIDGE_SALT := 20
const NOISE_LATTICE := 8


func run(ctx: WorldGenContext) -> void:
	ctx.terrain = ctx.layer(0)
	var land: Array[PackedInt32Array] = []
	var walls: Array[PackedInt32Array] = []
	for i in ctx.region_plans.size():
		land.append(PackedInt32Array())
		walls.append(PackedInt32Array())
	var edge := _nearest_region(ctx)
	for tile in ctx.terrain.size():
		if ctx.territory_of[tile] == WorldGenContext.NONE:
			walls[edge[tile]].append(tile)
		elif ctx.road[tile] == 1:
			ctx.terrain[tile] = _palette_index(ctx, AdventureRules.ROAD)
		else:
			land[ctx.region_of[tile]].append(tile)
	for i in ctx.region_plans.size():
		var theme := ctx.rules.theme(ctx.region_spec(i).theme)
		_paint(ctx, land[i], theme.base, theme.patches, PATCH_SALT)
		# The edge of the map isn't part of the region, so its tiles don't count toward the percentages.
		var inner := PackedInt32Array()
		var ridge := _sorted_ids(theme.ridge)
		for tile in walls[i]:
			if ctx.region_of[tile] == i:
				inner.append(tile)
			else:
				ctx.terrain[tile] = _palette_index(ctx, _most_common(theme.ridge))
		var rest := theme.ridge.duplicate()
		rest.erase(ridge[0])
		_paint(ctx, inner, ridge[0], rest, RIDGE_SALT)


## Everything gets `base`, then each other terrain takes its share where its noise is highest.
static func _paint(ctx: WorldGenContext, tiles: PackedInt32Array, base: StringName,
		shares: Dictionary[StringName, int], salt: int) -> void:
	var base_index := _palette_index(ctx, base)
	for tile in tiles:
		ctx.terrain[tile] = base_index
	var ids := _sorted_ids(shares)
	for i in ids.size():
		var left := tiles.size() * shares[ids[i]] / 100
		var patch := _palette_index(ctx, ids[i])
		for tile in WorldGenContext.by_noise(tiles, ctx.noise(salt + i, NOISE_LATTICE)):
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
