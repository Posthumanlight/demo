class_name ObstacleStep
extends WorldGenStep
## Fills land with ridges, where the noise is highest, until every territory has the walkable tiles it should have. Roads,
## nodes, crossings and open borders keep a free tile beside them. Land that ends up cut off from its node is filled too.

const NOISE_SALT := 4
const NOISE_LATTICE := 6
## Each round fills this part of the surplus (percent); cut-off pockets then take some of the rest.
const ROUND_PCT := 60
const MAX_ROUNDS := 8
## No round may leave a territory with less than this part of its target (percent).
const MIN_LEFT_PCT := 93


func run(ctx: WorldGenContext) -> void:
	var keep := _kept_free(ctx)
	var noise := ctx.noise(NOISE_SALT, NOISE_LATTICE)
	var seeds := PackedInt32Array()
	var fillable: Array[PackedInt32Array] = []
	var tiles := ctx.tiles_by_territory()
	for i in ctx.territory_plans.size():
		seeds.append(ctx.index(ctx.entrance_of(ctx.territory_plans[i].node)))
		var free := PackedInt32Array()
		for tile in tiles[i]:
			if keep[tile] == 0:
				free.append(tile)
		fillable.append(WorldGenContext.by_noise(free, noise))
	var next := PackedInt32Array()
	next.resize(fillable.size())
	var round_pct := PackedInt32Array()
	round_pct.resize(fillable.size())
	round_pct.fill(ROUND_PCT)
	for fill_round in MAX_ROUNDS:
		var before := ctx.territory_of.duplicate()
		for i in fillable.size():
			var surplus := ctx.territory_of.count(i) - ctx.territory_plans[i].target
			var to_fill := (surplus * round_pct[i] + 99) / 100
			while to_fill > 0 and next[i] < fillable[i].size():
				var tile := fillable[i][next[i]]
				next[i] += 1
				if ctx.territory_of[tile] == i:
					ctx.territory_of[tile] = WorldGenContext.NONE
					to_fill -= 1
		var reached := TerritoryFlood.run(ctx.size, ctx.territory_of, seeds)
		for tile in reached.size():
			if reached[tile] == 0:
				ctx.territory_of[tile] = WorldGenContext.NONE
		_undo_large_losses(ctx, before, round_pct)


## Takes back this round in every territory where it cut off too much land; the next one there fills less, elsewhere.
static func _undo_large_losses(ctx: WorldGenContext, before: PackedByteArray, round_pct: PackedInt32Array) -> void:
	var undone: Dictionary[int, bool] = {}
	for i in round_pct.size():
		var count := ctx.territory_of.count(i)
		if count * 100 < ctx.territory_plans[i].target * MIN_LEFT_PCT and count < before.count(i):
			undone[i] = true
			round_pct[i] = maxi(round_pct[i] / 3, 1)
	if undone.is_empty():
		return
	for tile in before.size():
		if undone.has(before[tile]):
			ctx.territory_of[tile] = before[tile]


static func _kept_free(ctx: WorldGenContext) -> PackedByteArray:
	var core := ctx.border_tiles(false)
	for tile in core.size():
		if ctx.occupied[tile] == 1 or ctx.road[tile] == 1:
			core[tile] = 1
	var out := ctx.widened(core)
	for tile in out.size():
		if ctx.trail[tile] == 1:
			out[tile] = 1
	return out
