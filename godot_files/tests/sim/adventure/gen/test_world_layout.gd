extends GutTest
## The first generator steps: map size, region places, regions and territories (strategic-map-generation.md §4).

const NONE := AdventureMapDef.NO_TERRITORY

var _rules := AdventureRules.load_default()
var _duel := WorldGenFixtures.shipped(&"border_duel", _rules)


func _all_open(size: Vector2i) -> PackedByteArray:
	var open := PackedByteArray()
	open.resize(size.x * size.y)
	open.fill(1)
	return open


## Tiles of `value` reached from its first tile by orthogonal steps inside it.
func _connected_part(layer: PackedByteArray, size: Vector2i, value: int) -> int:
	var queue: Array[int] = [layer.find(value)]
	var seen := {queue[0]: true}
	while not queue.is_empty():
		var tile: int = queue.pop_back()
		var cell := Vector2i(tile % size.x, tile / size.x)
		for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + dir
			var index := next.y * size.x + next.x
			if Rect2i(Vector2i.ZERO, size).has_point(next) and layer[index] == value and not seen.has(index):
				seen[index] = true
				queue.append(index)
	return seen.size()


func _layout(template: WorldTemplate, seed_value: int, steps := 3) -> WorldGenContext:
	return WorldGenFixtures.run(template, seed_value, _rules,
			[LayoutStep.new(), RegionStep.new(), TerritoryStep.new()].slice(0, steps))


func test_growth_claims_all_in_proportion() -> void:
	var size := Vector2i(40, 40)
	var noise := IntNoise.field(5, size, 8, 2)
	var owner := BalancedGrowth.grow(size, _all_open(size), PackedInt32Array([205, 230, 1220]),
			PackedInt32Array([100, 100, 200]), noise)
	assert_eq(owner.count(NONE), 0)
	var counts := WorldGenFixtures.counts(owner, 3)
	assert_almost_eq(counts[0], 400, 40)
	assert_almost_eq(counts[1], 400, 40)
	assert_almost_eq(counts[2], 800, 80)


func test_grown_areas_are_connected() -> void:
	var size := Vector2i(40, 40)
	for seed_value in 20:
		var owner := BalancedGrowth.grow(size, _all_open(size), PackedInt32Array([205, 230, 1220]),
				PackedInt32Array([1, 1, 1]), IntNoise.field(seed_value, size, 8, 2))
		for value in 3:
			assert_eq(_connected_part(owner, size, value), owner.count(value), "seed %d, area %d" % [seed_value, value])


func test_enclosed_seed_stops_growing() -> void:
	# Seed 0 sits in a closed 2x1 room at the left; seed 1 gets everything else.
	var size := Vector2i(8, 3)
	var open := _all_open(size)
	for tile: int in [0, 1, 2, 10, 16, 17, 18]:
		open[tile] = 0
	var noise := IntNoise.field(1, size, 4, 1)
	var owner := BalancedGrowth.grow(size, open, PackedInt32Array([8, 12]), PackedInt32Array([50, 1]), noise)
	assert_eq(owner.count(0), 2)
	assert_eq(owner.count(1), 15)
	assert_eq(owner.count(NONE), 7)


func test_size_follows_the_rolled_nodes() -> void:
	var sizes := {}
	for seed_value in range(1, 7):
		var ctx := _layout(_duel, seed_value, 1)
		var land := 0
		for plan in ctx.region_plans:
			land += plan.spec.land(plan.node_count, _rules.tuning)
		assert_eq(ctx.size, Vector2i.ONE * _rules.tuning.map_side(land))
		assert_between(ctx.region_plans[1].node_count, 3, 5)
		sizes[ctx.region_plans[1].node_count] = true
	assert_gt(sizes.size(), 1, "the middle's node count varies")


func test_every_region_gets_its_territories() -> void:
	var template := WorldGenFixtures.shipped(&"border_duel", _rules)
	template.regions[0].nodes = Vector2i(3, 5)
	template.regions[2].nodes = Vector2i(3, 5)
	for seed_value in range(1, 6):
		var ctx := _layout(template, seed_value)
		assert_eq(ctx.failure, "")
		assert_eq(ctx.region_plans[0].node_count, ctx.region_plans[2].node_count, "starts roll once")
		var cities := [0, 0, 0]
		var nodes := [0, 0, 0]
		for plan in ctx.territory_plans:
			(cities if plan.is_city else nodes)[plan.region] += 1
		assert_eq(cities, [1, 1, 1])
		assert_eq(nodes, ctx.region_plans.map(func(plan: RegionPlan) -> int: return plan.node_count))


## Within the tolerance that SizeCheck allows the finished map; about one map in ten is off by more than 15 %.
func test_territories_fill_their_region_in_proportion() -> void:
	for seed_value in range(1, 4):
		var ctx := _layout(_duel, seed_value)
		var land := [0, 0, 0]
		var targets := [0, 0, 0]
		var counts := WorldGenFixtures.counts(ctx.territory_of, ctx.territory_plans.size())
		for i in counts.size():
			land[ctx.territory_plans[i].region] += counts[i]
			targets[ctx.territory_plans[i].region] += ctx.territory_plans[i].target
		for i in counts.size():
			var plan := ctx.territory_plans[i]
			var expected: int = land[plan.region] * plan.target / targets[plan.region]
			assert_almost_eq(counts[i], expected, expected * _rules.tuning.size_tolerance_pct / 100,
					"seed %d, territory %d" % [seed_value, i])


func test_territories_stay_inside_their_region() -> void:
	var ctx := _layout(_duel, 3)
	var outside := 0
	for tile in ctx.territory_of.size():
		var territory := ctx.territory_of[tile]
		var region := NONE if territory == NONE else ctx.territory_plans[territory].region
		outside += int(region != ctx.region_of[tile])
	assert_eq(outside, 0)


func test_the_map_edge_stays_empty() -> void:
	var ctx := _layout(_duel, 1)
	for i in ctx.size.x:
		for depth in _rules.tuning.frame:
			for cell: Vector2i in [Vector2i(i, depth), Vector2i(depth, i), Vector2i(i, ctx.size.y - 1 - depth),
					Vector2i(ctx.size.x - 1 - depth, i)]:
				assert_eq(ctx.region_of[ctx.index(cell)], NONE)


func test_layout_varies_by_seed_and_repeats() -> void:
	assert_eq(_layout(_duel, 1).territory_of, _layout(_duel, 1).territory_of)
	var places := {}
	for seed_value in range(1, 21):
		var seat := _layout(_duel, seed_value, 1).region_plans[0].seat
		var size := _layout(_duel, seed_value, 1).size
		places[Vector2i(seat.x * 3 / size.x, seat.y * 3 / size.y)] = true
	assert_eq(places.size(), 4, "the first region starts at every side of the map")
	var first := WorldGenFixtures.run(_duel, 1, _rules, [LayoutStep.new(), RegionStep.new()], 0)
	var second := WorldGenFixtures.run(_duel, 1, _rules, [LayoutStep.new(), RegionStep.new()], 1)
	assert_ne(first.region_of, second.region_of, "every attempt is different")


func test_connected_regions_that_do_not_touch_fail() -> void:
	var template := WorldGenFixtures.template([Vector2i(5, 5), Vector2i(95, 95), Vector2i(50, 50), Vector2i(95, 5),
			Vector2i(5, 95)], [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 3), Vector2i(2, 4)])
	var ctx := _layout(template, 1)
	assert_eq(ctx.failure, "regions 'r0' and 'r1' are connected but don't touch")
	assert_eq(ctx.territory_plans.size(), 0, "later steps are skipped")


func test_regions_on_the_same_spot_fail() -> void:
	var template := WorldGenFixtures.template([Vector2i(50, 50), Vector2i(50, 50)], [Vector2i(0, 1)])
	template.regions[0].at = Vector2i(0, 0)
	template.regions[1].at = Vector2i(0, 0)
	var failures := {}
	for seed_value in 15:
		failures[_layout(template, seed_value).failure] = true
	assert_true(failures.has("region 'r1' has no room"), str(failures.keys()))
	failures.erase("region 'r0' has no room")
	failures.erase("region 'r1' has no room")
	assert_eq(failures.keys(), [""], "either there is no room or it works")
