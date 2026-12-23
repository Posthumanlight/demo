extends GutTest
## Nodes, roads, obstacles and terrain (strategic-map-generation.md §4, §5.1).

const NONE := AdventureMapDef.NO_TERRITORY

var _rules := AdventureRules.load_default()
## border_duel after the terrain step, seeds 1..5; attempts that fail are left out.
var _maps: Array = []


func before_all() -> void:
	var duel := WorldGenFixtures.shipped(&"border_duel", _rules)
	for seed_value in range(1, 6):
		var ctx := WorldGenFixtures.run(duel, seed_value, _rules, WorldGenFixtures.pipeline(8))
		if ctx.failure.is_empty():
			_maps.append(ctx)
		else:
			gut.p("seed %d: %s" % [seed_value, ctx.failure])


func _terrain_count(ctx: WorldGenContext, region: int, id: StringName) -> int:
	var count := 0
	for tile in ctx.terrain.size():
		if ctx.region_of[tile] == region and ctx.terrain_ids[ctx.terrain[tile]] == id:
			count += 1
	return count


func test_most_attempts_succeed() -> void:
	assert_gt(_maps.size(), 3)


func test_each_territory_has_one_node_of_its_kind() -> void:
	for ctx: WorldGenContext in _maps:
		assert_eq(ctx.objects.size(), ctx.territory_plans.size())
		for i in ctx.territory_plans.size():
			var plan: TerritoryPlan = ctx.territory_plans[i]
			assert_eq(plan.node.def_id, &"city" if plan.is_city else &"control_node")
			assert_eq(plan.node.territory, i)
			for cell in _rules.object_def(plan.node.def_id).footprint(plan.node.anchor).map(
					func(c: Vector2i) -> int: return ctx.territory_of[ctx.index(c)]):
				assert_eq(cell, i)


func test_nodes_stand_inside_their_territory_not_at_its_edge() -> void:
	var ctx := WorldGenFixtures.run(WorldGenFixtures.shipped(&"border_duel", _rules), 1, _rules,
			WorldGenFixtures.pipeline(5))
	for i in ctx.territory_plans.size():
		var plan := ctx.territory_plans[i]
		var area := Rect2i(plan.node.anchor, _rules.object_def(plan.node.def_id).size).grow(3)
		var own := 0
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				own += int(ctx.territory_of[ctx.index(Vector2i(x, y))] == i)
		assert_eq(own, area.get_area(), "territory %d" % i)


func test_roads_join_nodes_and_cross_every_crossing() -> void:
	for ctx: WorldGenContext in _maps:
		var only_roads := ctx.layer(NONE)
		for tile in ctx.road.size():
			if ctx.road[tile] == 1:
				only_roads[tile] = 0
				assert_ne(ctx.territory_of[tile], NONE, "roads lie on open land")
		var entrance := ctx.entrance_of(ctx.territory_plans[0].node)
		var reached := TerritoryFlood.run(ctx.size, only_roads, PackedInt32Array([ctx.index(entrance)]))
		for plan: TerritoryPlan in ctx.territory_plans:
			assert_eq(reached[ctx.index(ctx.entrance_of(plan.node))], 1, "every node is on the road network")
		for link: TerritoryLink in ctx.links:
			if link.is_crossing():
				assert_true(link.cells.any(func(cell: Vector2i) -> bool: return ctx.road[ctx.index(cell)] == 1))


func test_walkable_tiles_hit_the_target() -> void:
	for ctx: WorldGenContext in _maps:
		for i in ctx.territory_plans.size():
			var target: int = ctx.territory_plans[i].target
			assert_almost_eq(ctx.territory_of.count(i), target, target / 5, "territory %d" % i)


## Filling land can cut off a pocket that is then filled too; that must not eat up the territory (three_crowns seed 3 did).
func test_cut_off_pockets_do_not_shrink_a_territory() -> void:
	var ctx := WorldGenFixtures.run(WorldGenFixtures.shipped(&"three_crowns", _rules), 3, _rules,
			WorldGenFixtures.pipeline(6))
	var before := WorldGenFixtures.counts(ctx.territory_of, ctx.territory_plans.size())
	ObstacleStep.new().run(ctx)
	for i in before.size():
		var target := ctx.territory_plans[i].target
		assert_between(ctx.territory_of.count(i), mini(before[i], target) * 9 / 10, maxi(before[i], target))


func test_obstacles_keep_every_link_open() -> void:
	for ctx: WorldGenContext in _maps:
		var pairs: Array[Vector2i] = []
		for link: TerritoryLink in ctx.links:
			pairs.append(Vector2i(link.a, link.b))
		pairs.sort()
		var touching := AdventureMapGraph.contacts(ctx.size, ctx.territory_of).keys()
		touching.sort()
		assert_eq(pairs, touching)


func test_no_pockets_are_left() -> void:
	for ctx: WorldGenContext in _maps:
		var seeds := PackedInt32Array()
		for plan: TerritoryPlan in ctx.territory_plans:
			seeds.append(ctx.index(ctx.entrance_of(plan.node)))
		assert_eq(TerritoryFlood.run(ctx.size, ctx.territory_of, seeds).count(1),
				ctx.territory_of.size() - ctx.territory_of.count(NONE))


func test_terrain_fits_the_land() -> void:
	for ctx: WorldGenContext in _maps:
		var wrong := 0
		for tile in ctx.terrain.size():
			var id := ctx.terrain_ids[ctx.terrain[tile]]
			var passable: bool = _rules.terrain(id).passable
			wrong += int(passable != (ctx.territory_of[tile] != NONE)) + int((id == &"road") != (ctx.road[tile] == 1))
		assert_eq(wrong, 0)


func test_patches_have_exact_percentages() -> void:
	for ctx: WorldGenContext in _maps:
		var open := {0: 0, 1: 0}
		for tile in ctx.terrain.size():
			if ctx.region_of[tile] in open and ctx.territory_of[tile] != NONE and ctx.road[tile] == 0:
				open[ctx.region_of[tile]] += 1
		assert_eq(_terrain_count(ctx, 1, &"rough"), open[1] * 25 / 100, "badlands: 25 % rough")
		assert_eq(_terrain_count(ctx, 1, &"dirt"), open[1] - open[1] * 25 / 100)
		assert_eq(_terrain_count(ctx, 0, &"rough"), open[0] * 8 / 100, "grassland: 8 % rough")
		assert_eq(_terrain_count(ctx, 0, &"forest"), open[0] * 14 / 100, "grassland: 14 % forest")


func _stretches(ctx: WorldGenContext) -> Array[PackedInt32Array]:
	return BarrierStretches.find(ctx.size, ctx.territory_of, ctx.region_of)


func test_each_stretch_has_one_terrain() -> void:
	for ctx: WorldGenContext in _maps:
		var mixed := 0
		for stretch in _stretches(ctx):
			for tile in stretch:
				mixed += int(ctx.terrain[tile] != ctx.terrain[stretch[0]])
		assert_eq(mixed, 0)


## A stretch goes to the terrain furthest below its share, so no terrain gets more than one stretch too much.
func test_barrier_shares_stay_near_the_theme() -> void:
	for ctx: WorldGenContext in _maps:
		for region in ctx.region_plans.size():
			var painted: Dictionary[StringName, int] = {}
			var total := 0
			var largest := 0
			for stretch in _stretches(ctx):
				if BarrierStretches.region_of(stretch, ctx.region_of) == region:
					var id := ctx.terrain_ids[ctx.terrain[stretch[0]]]
					painted[id] = painted.get(id, 0) + stretch.size()
					total += stretch.size()
					largest = maxi(largest, stretch.size())
			var shares := _rules.theme(ctx.region_spec(region).theme).ridge
			for id in painted:
				assert_true(shares.has(id), "%s belongs to the theme" % id)
				assert_lte(painted[id] - total * shares[id] / 100, largest, "region %d, %s" % [region, id])


func test_the_edge_of_the_map_is_the_most_common_barrier() -> void:
	# Mountain, in both themes of border_duel.
	for ctx: WorldGenContext in _maps:
		var others := 0
		for tile in ctx.terrain.size():
			others += int(ctx.region_of[tile] == NONE and ctx.terrain_ids[ctx.terrain[tile]] != &"mountain")
		assert_eq(others, 0)


func test_blocked_tiles_are_the_same_before_and_after_painting() -> void:
	var duel := WorldGenFixtures.shipped(&"border_duel", _rules)
	var before := WorldGenFixtures.run(duel, 1, _rules, WorldGenFixtures.pipeline(7)).territory_of
	assert_eq(WorldGenFixtures.run(duel, 1, _rules, WorldGenFixtures.pipeline(8)).territory_of, before)
