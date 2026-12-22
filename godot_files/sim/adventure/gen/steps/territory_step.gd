class_name TerritoryStep
extends WorldGenStep
## Divides each region into territories: seats spread evenly over the region, then the same growth as for regions. The
## most central seats become cities.

const NOISE_SALT := 2
const NOISE_LATTICE := 8
## Rounds of moving every seat to the middle of the land nearest to it.
const RELAX_ROUNDS := 3


func run(ctx: WorldGenContext) -> void:
	ctx.territory_of = ctx.layer(WorldGenContext.NONE)
	var noise := ctx.noise(NOISE_SALT, NOISE_LATTICE)
	var tiles: Array[PackedInt32Array] = []
	for i in ctx.region_plans.size():
		tiles.append(PackedInt32Array())
	for tile in ctx.region_of.size():
		if ctx.region_of[tile] != WorldGenContext.NONE:
			tiles[ctx.region_of[tile]].append(tile)
	for region in ctx.region_plans.size():
		_divide(ctx, region, tiles[region], noise)


func _divide(ctx: WorldGenContext, region: int, tiles: PackedInt32Array, noise: PackedInt32Array) -> void:
	var plan := ctx.region_plans[region]
	var seats := _spread(ctx, tiles, plan.spec.cities + plan.node_count)
	var centre := _mean(ctx, tiles)
	seats.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var to_a := (a - centre).length_squared()
		var to_b := (b - centre).length_squared()
		return to_a < to_b or (to_a == to_b and ctx.index(a) < ctx.index(b)))
	var first := ctx.territory_plans.size()
	var seeds := PackedInt32Array()
	var targets := PackedInt32Array()
	for i in seats.size():
		var territory := TerritoryPlan.new()
		territory.region = region
		territory.is_city = i < plan.spec.cities
		territory.seat = seats[i]
		territory.target = ctx.tuning.territory_tiles(territory.is_city)
		ctx.territory_plans.append(territory)
		seeds.append(ctx.index(seats[i]))
		targets.append(territory.target)
	var open := ctx.layer(0)
	for tile in tiles:
		open[tile] = 1
	var owner := BalancedGrowth.grow(ctx.size, open, seeds, targets, noise)
	for tile in tiles:
		if owner[tile] != BalancedGrowth.NONE:
			ctx.territory_of[tile] = first + owner[tile]


## `count` seats spread over the tiles: each new one as far as possible from the others, then evened out.
func _spread(ctx: WorldGenContext, tiles: PackedInt32Array, count: int) -> Array[Vector2i]:
	var seats: Array[Vector2i] = [ctx.cell_at(tiles[ctx.random.roll(0, tiles.size() - 1)])]
	var distance := PackedInt32Array()
	distance.resize(tiles.size())
	distance.fill(1 << 30)
	while seats.size() < count:
		var farthest := 0
		for i in tiles.size():
			distance[i] = mini(distance[i], (ctx.cell_at(tiles[i]) - seats[-1]).length_squared())
			if distance[i] > distance[farthest]:
				farthest = i
		seats.append(ctx.cell_at(tiles[farthest]))
	for relax_round in RELAX_ROUNDS:
		var nearest: Array[PackedInt32Array] = []
		for i in count:
			nearest.append(PackedInt32Array())
		for tile in tiles:
			nearest[_nearest_index(ctx.cell_at(tile), seats)].append(tile)
		for i in count:
			seats[i] = _nearest_tile(ctx, nearest[i], _mean(ctx, nearest[i]))
	return seats


static func _nearest_index(cell: Vector2i, seats: Array[Vector2i]) -> int:
	var best := 0
	var best_distance := 1 << 30
	for i in seats.size():
		var distance := (cell - seats[i]).length_squared()
		if distance < best_distance:
			best_distance = distance
			best = i
	return best


## The tile of the list closest to a place that may lie outside it.
static func _nearest_tile(ctx: WorldGenContext, tiles: PackedInt32Array, place: Vector2i) -> Vector2i:
	var best := ctx.cell_at(tiles[0])
	for tile in tiles:
		if (ctx.cell_at(tile) - place).length_squared() < (best - place).length_squared():
			best = ctx.cell_at(tile)
	return best


static func _mean(ctx: WorldGenContext, tiles: PackedInt32Array) -> Vector2i:
	var sum := Vector2i.ZERO
	for tile in tiles:
		sum += ctx.cell_at(tile)
	return sum / tiles.size()
