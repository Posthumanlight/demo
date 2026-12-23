extends GutTest
## Links, ridges and crossings (strategic-map-generation.md §4.1-§4.2).

const NONE := AdventureMapDef.NO_TERRITORY
const SEEDS := 8

var _rules := AdventureRules.load_default()
## border_duel after the border and node steps, seeds 1..SEEDS; attempts that fail are left out.
var _maps: Array = []


func before_all() -> void:
	var duel := WorldGenFixtures.shipped(&"border_duel", _rules)
	for seed_value in range(1, SEEDS + 1):
		var ctx := WorldGenFixtures.run(duel, seed_value, _rules, WorldGenFixtures.pipeline(5))
		if ctx.failure.is_empty():
			_maps.append(ctx)


## Two regions side by side: A over B on the left (region 0), C on the right (region 1).
func _side_by_side(crossings: int) -> WorldGenContext:
	var rows: Array[String] = []
	for y in 20:
		rows.append(("A" if y < 10 else "B").repeat(15) + "C".repeat(15))
	return WorldGenFixtures.from_rows(_rules, rows, ["AB", "C"], crossings)


func _link_pairs(ctx: WorldGenContext) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for link in ctx.links:
		out.append(Vector2i(link.a, link.b))
	out.sort()
	return out


func _crossings(ctx: WorldGenContext) -> Array:
	return ctx.links.filter(func(link: TerritoryLink) -> bool: return link.is_crossing())


func test_most_attempts_succeed() -> void:
	assert_gt(_maps.size(), SEEDS * 6 / 10)


func test_the_links_are_exactly_the_touching_pairs() -> void:
	for ctx: WorldGenContext in _maps:
		var touching := AdventureMapGraph.contacts(ctx.size, ctx.territory_of).keys()
		touching.sort()
		assert_eq(_link_pairs(ctx), touching)


func test_links_inside_a_region_connect_it() -> void:
	for ctx: WorldGenContext in _maps:
		for region in ctx.region_plans.size():
			var reached := {}
			for i in ctx.territory_plans.size():
				if ctx.territory_plans[i].region == region:
					reached[i] = reached.is_empty()
			for pass_index in reached.size():
				for link: TerritoryLink in ctx.links:
					if not link.is_crossing() and reached.has(link.a) and (reached[link.a] or reached[link.b]):
						reached[link.a] = true
						reached[link.b] = true
			assert_false(false in reached.values(), "region %d is connected" % region)


func test_regions_meet_only_at_crossings() -> void:
	for ctx: WorldGenContext in _maps:
		var count := {}
		for link: TerritoryLink in ctx.links:
			var regions := Vector2i(ctx.territory_plans[link.a].region, ctx.territory_plans[link.b].region)
			assert_eq(link.is_crossing(), regions.x != regions.y)
			if link.is_crossing():
				count[regions] = count.get(regions, 0) + 1
		assert_eq(count, {Vector2i(0, 1): 2, Vector2i(1, 2): 2})


func test_two_crossings_use_different_pairs() -> void:
	for ctx: WorldGenContext in _maps:
		var pairs := {}
		for link: TerritoryLink in _crossings(ctx):
			pairs[Vector2i(link.a, link.b)] = true
		assert_eq(pairs.size(), 4)


func test_guard_on_the_centre_closes_the_crossing() -> void:
	for ctx: WorldGenContext in _maps:
		for link: TerritoryLink in _crossings(ctx):
			assert_eq(link.cells.size(), 18)
			assert_has(link.cells, link.centre)
			var closed := ctx.territory_of.duplicate()
			for y in range(-1, 2):
				for x in range(-1, 2):
					closed[ctx.index(link.centre + Vector2i(x, y))] = NONE
			assert_false(AdventureMapGraph.contacts(ctx.size, closed).has(Vector2i(link.a, link.b)))


## Measured from the city's real entrance and around its walls. The generator takes the places that come closest to one distance, so it is
## never exact.
func test_start_cities_are_equally_far_from_their_nearest_crossing() -> void:
	for ctx: WorldGenContext in _maps:
		var open := PackedInt32Array()
		for tile in ctx.territory_of.size():
			open.append(0 if ctx.territory_of[tile] == NONE or ctx.occupied[tile] == 1 else 1)
		var distances := PackedInt32Array()
		for i in ctx.territory_plans.size():
			var plan: TerritoryPlan = ctx.territory_plans[i]
			if plan.is_city and ctx.region_spec(plan.region).is_start():
				var walk := TileSearch.run(ctx.size, open, PackedInt32Array([ctx.index(ctx.entrance_of(plan.node))]))
				var costs := _crossings(ctx).filter(func(link: TerritoryLink) -> bool:
					return plan.region in [ctx.territory_plans[link.a].region, ctx.territory_plans[link.b].region]) \
						.map(func(link: TerritoryLink) -> int: return walk.cost_at(link.centre))
				distances.append(costs.min())
		assert_eq(distances.size(), 2)
		assert_lte(absi(distances[0] - distances[1]) * 100,
				maxi(distances[0], distances[1]) * _rules.tuning.travel_tolerance_pct, str(distances))


func test_every_territory_is_in_one_piece() -> void:
	for ctx: WorldGenContext in _maps:
		var seeds := PackedInt32Array()
		for plan: TerritoryPlan in ctx.territory_plans:
			assert_eq(ctx.territory_of[ctx.index(plan.seat)], seeds.size(), "the seat is on open land")
			seeds.append(ctx.index(plan.seat))
		var reached := TerritoryFlood.run(ctx.size, ctx.territory_of, seeds)
		assert_eq(reached.count(1), ctx.territory_of.size() - ctx.territory_of.count(NONE))


func test_ridges_inside_a_region_are_one_tile_thick() -> void:
	var ctx := WorldGenFixtures.from_rows(_rules, ["AAAAAABBBBBB", "AAAAAABBBBBB", "AAAAAABBBBBB"], ["AB"], 0)
	BorderStep.new().run(ctx)
	assert_eq(ctx.failure, "region 'r0' can't be linked together", "3 tiles of border are too few for a link")
	var tall: Array[String] = []
	for y in 12:
		tall.append("AAAABBBB" if y < 6 else "CCCCDDDD")
	var walls := {}
	for seed_value in range(1, 12):
		ctx = WorldGenFixtures.from_rows(_rules, tall, ["ABCD"], 0, seed_value)
		_rules.tuning.min_contact = 4
		BorderStep.new().run(ctx)
		_rules.tuning.min_contact = 5
		assert_eq(ctx.failure, "")
		walls[ctx.territory_of.count(NONE)] = true
		assert_lt(ctx.territory_of.count(NONE), 8, "at most one short border and the corner contacts are walled")
	assert_gt(walls.size(), 1, "links vary by seed")


func test_crossing_through_a_straight_border() -> void:
	var ctx := _side_by_side(1)
	BorderStep.new().run(ctx)
	assert_eq(ctx.failure, "")
	var link: TerritoryLink = _crossings(ctx)[0]
	assert_eq(link.b, 2)
	assert_between(link.centre.x, 13, 15)
	for y in range(-2, 3):
		var row := PackedInt32Array()
		for x in range(-1, 3):
			row.append(ctx.territory_of[ctx.index(link.centre + Vector2i(x, y))])
		if absi(y) == 2:
			assert_eq(row, PackedInt32Array([NONE, NONE, NONE, NONE]), "walls on both sides")
		else:
			assert_eq(row, PackedInt32Array([link.a, link.a, 2, 2]), "three lanes")


func test_second_crossing_joins_another_pair() -> void:
	var ctx := _side_by_side(2)
	BorderStep.new().run(ctx)
	assert_eq(ctx.failure, "")
	assert_eq(_crossings(ctx).map(func(link: TerritoryLink) -> int: return link.a).size(), 2)
	assert_eq(_link_pairs(ctx), [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)] as Array[Vector2i])


func test_no_legal_stamp_fails_the_attempt() -> void:
	var rows: Array[String] = []
	for y in 20:
		rows.append("A".repeat(14) + ("AB" if y == 9 or y == 10 else "^^") + "B".repeat(14))
	var ctx := WorldGenFixtures.from_rows(_rules, rows, ["A", "B"], 1)
	BorderStep.new().run(ctx)
	assert_eq(ctx.failure, "no place for a crossing between the regions 'r0' and 'r1'")


func test_two_crossings_need_two_pairs() -> void:
	var rows: Array[String] = []
	for y in 20:
		rows.append("A".repeat(15) + "B".repeat(15))
	var ctx := WorldGenFixtures.from_rows(_rules, rows, ["A", "B"], 2)
	BorderStep.new().run(ctx)
	assert_eq(ctx.failure, "no place for a second crossing between the regions 'r0' and 'r1'")
