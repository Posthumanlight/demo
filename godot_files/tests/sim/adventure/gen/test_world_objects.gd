extends GutTest
## Objects and guards (strategic-map-generation.md §4.3-§4.4, §5.2).

const NONE := AdventureMapDef.NO_TERRITORY

var _rules := AdventureRules.load_default()
var _duel := WorldGenFixtures.shipped(&"border_duel", _rules)
## border_duel after all steps, seeds 4..8; attempts that fail are left out.
var _maps: Array = []


func before_all() -> void:
	for seed_value in range(4, 9):
		var ctx := WorldGenFixtures.run(_duel, seed_value, _rules, WorldGenFixtures.pipeline(10))
		if ctx.failure.is_empty():
			_maps.append(ctx)
		else:
			gut.p("seed %d: %s" % [seed_value, ctx.failure])


func _def(item: AdventureObject) -> MapObjectDef:
	return _rules.object_def(item.def_id)


## Sorted object ids of a territory without its node.
func _objects_of(ctx: WorldGenContext, territory: int) -> Array[String]:
	var out: Array[String] = []
	for item in ctx.objects:
		if item.territory == territory and not _def(item).is_node():
			out.append(String(item.def_id))
	out.sort()
	return out


## Territory index -> its place among the territories of its region.
func _territories_of(ctx: WorldGenContext, region: int) -> Array[int]:
	var out: Array[int] = []
	for i in ctx.territory_plans.size():
		if ctx.territory_plans[i].region == region:
			out.append(i)
	return out


func _chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func test_most_attempts_succeed() -> void:
	assert_gt(_maps.size(), 3)


func test_ring_rule_holds_for_every_solid_object() -> void:
	for ctx: WorldGenContext in _maps:
		var covered := {}
		for item in ctx.objects:
			for cell in _def(item).footprint(item.anchor):
				assert_false(covered.has(cell), "no overlaps")
				covered[cell] = item.id
				assert_eq(ctx.road[ctx.index(cell)], 0, "off the road")
		for item in ctx.objects:
			assert_eq(ctx.territory_of[ctx.index(ctx.entrance_of(item))], item.territory)
			if not _def(item).is_solid():
				continue
			var ring := Rect2i(item.anchor, _def(item).size).grow(1)
			for y in range(ring.position.y, ring.end.y):
				for x in range(ring.position.x, ring.end.x):
					var cell := Vector2i(x, y)
					if covered.get(cell, item.id) != item.id or not ctx.is_open(cell):
						fail_test("%s at %s: %s is not free" % [item.def_id, item.anchor, cell])


func test_objects_never_split_their_territory() -> void:
	for ctx: WorldGenContext in _maps:
		var walkable := ctx.territory_of.duplicate()
		for item in ctx.objects:
			if _def(item).is_solid():
				for cell in _def(item).footprint(item.anchor):
					walkable[ctx.index(cell)] = NONE
		var seeds := PackedInt32Array()
		for plan: TerritoryPlan in ctx.territory_plans:
			seeds.append(ctx.index(ctx.entrance_of(plan.node)))
		assert_eq(TerritoryFlood.run(ctx.size, walkable, seeds).count(1), walkable.size() - walkable.count(NONE))


func test_the_ring_stays_inside_the_territory() -> void:
	# An open border runs through x = 6; walking around an object there would lead through the other territory.
	var rows: Array[String] = []
	for y in 7:
		rows.append("^^^^^^^^^^^^^" if y == 0 or y == 6 else "^AAAAABBBBBB^")
	var ctx := WorldGenFixtures.from_rows(_rules, rows, ["AB"], 0)
	var spots := SiteFinder.new(ctx).spots(0, _rules.object_def(&"market"))
	assert_eq(spots, [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)] as Array[Vector2i])


func test_nothing_but_the_guard_stands_in_a_crossing() -> void:
	for ctx: WorldGenContext in _maps:
		for link in ctx.links:
			for item in ctx.objects:
				for cell in _def(item).footprint(item.anchor):
					assert_false(link.cells.has(cell), "%s in a crossing" % item.def_id)
			for guard in ctx.guards:
				assert_true(guard.id == link.guard_id or not link.cells.has(guard.cell))


func test_counts_follow_the_content_profile() -> void:
	for ctx: WorldGenContext in _maps:
		for i in ctx.territory_plans.size():
			var plan: TerritoryPlan = ctx.territory_plans[i]
			var part := _rules.content(ctx.region_spec(plan.region).content).for_territory(plan.is_city)
			var count := {}
			for id in _objects_of(ctx, i):
				var category := _rules.object_def(id).category
				count[category] = count.get(category, 0) + 1
			for category: MapObjectDef.Category in [MapObjectDef.Category.SITE, MapObjectDef.Category.BUILDING,
					MapObjectDef.Category.PICKUP]:
				var limits := part.count_range(category)
				assert_between(count.get(category, 0), limits.x, limits.y)


func test_home_city_has_a_gold_mine_and_a_farm() -> void:
	for ctx: WorldGenContext in _maps:
		for region: int in [0, 2]:
			var city := _objects_of(ctx, _territories_of(ctx, region)[0])
			assert_has(city, "gold_mine")
			assert_has(city, "farm")


func test_start_regions_get_the_same_objects() -> void:
	for ctx: WorldGenContext in _maps:
		var west := _territories_of(ctx, 0)
		var east := _territories_of(ctx, 2)
		assert_eq(west.size(), east.size())
		for i in west.size():
			assert_eq(_objects_of(ctx, west[i]), _objects_of(ctx, east[i]))


func test_guard_strengths() -> void:
	var guarded_mines := 0
	for ctx: WorldGenContext in _maps:
		var by_id := {}
		for item in ctx.objects:
			by_id[item.id] = item
		for guard in ctx.guards:
			if guard.object_id == 0:
				assert_eq(guard.strength, 600, "crossings have level 3")
				continue
			var item: AdventureObject = by_id[guard.object_id]
			var level := ctx.region_spec(ctx.territory_plans[item.territory].region).guard
			assert_eq(guard.strength, level * (100 + _def(item).value / 10))
			if item.def_id == &"gold_mine" and level == 1:
				guarded_mines += 1
				assert_eq(guard.strength, 250)
	assert_gt(guarded_mines, 0)


func test_every_crossing_has_its_guard_on_the_centre() -> void:
	for ctx: WorldGenContext in _maps:
		for link in ctx.links:
			if link.is_crossing():
				var guards := ctx.guards.filter(func(guard: AdventureGuard) -> bool: return guard.id == link.guard_id)
				assert_eq(guards.size(), 1)
				assert_eq(guards[0].cell, link.centre)


func test_the_most_valuable_objects_are_guarded() -> void:
	for ctx: WorldGenContext in _maps:
		var guarded := {}
		for guard in ctx.guards:
			guarded[guard.object_id] = true
		for i in ctx.territory_plans.size():
			var plan: TerritoryPlan = ctx.territory_plans[i]
			var part := _rules.content(ctx.region_spec(plan.region).content).for_territory(plan.is_city)
			var items := ctx.objects.filter(func(item: AdventureObject) -> bool:
				return item.territory == i and not _def(item).is_node())
			var count := items.filter(func(item: AdventureObject) -> bool: return guarded.has(item.id)).size()
			assert_eq(count, (items.size() * part.guarded_pct + 50) / 100, "territory %d" % i)


func test_object_guards_stay_off_the_roads() -> void:
	for ctx: WorldGenContext in _maps:
		var entrances := {}
		for item in ctx.objects:
			entrances[item.id] = ctx.entrance_of(item)
		for guard in ctx.guards:
			if guard.object_id == 0:
				continue
			assert_eq(_chebyshev(guard.cell, entrances[guard.object_id]), 1, "beside the visit tile")
			assert_true(ctx.is_open(guard.cell))
			for plan: TerritoryPlan in ctx.territory_plans:
				assert_gt(_chebyshev(guard.cell, ctx.entrance_of(plan.node)), 1)
			for y in range(-1, 2):
				for x in range(-1, 2):
					assert_eq(ctx.road[ctx.index(guard.cell + Vector2i(x, y))], 0)


func test_guards_and_objects_share_one_id_sequence() -> void:
	for ctx: WorldGenContext in _maps:
		var ids: Array[int] = []
		for item in ctx.objects:
			ids.append(item.id)
		for guard in ctx.guards:
			ids.append(guard.id)
		assert_eq(ids, Array(range(1, ids.size() + 1), TYPE_INT, "", null))


func test_guard_level_zero_places_no_guard() -> void:
	var template := WorldGenFixtures.shipped(&"border_duel", _rules)
	for region in template.regions:
		region.guard = 0
	for link in template.connections:
		link.guard = 0
	for seed_value in range(1, 6):
		var ctx := WorldGenFixtures.run(template, seed_value, _rules, WorldGenFixtures.pipeline(10))
		if ctx.failure.is_empty():
			assert_eq(ctx.guards.size(), 0)
			assert_gt(ctx.objects.size(), 0)
			return
	fail_test("no attempt succeeded")
