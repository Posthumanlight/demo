class_name WorldGenFixtures
extends RefCounted
## Runs parts of the world generator in tests (test-only).


static func shipped(id: StringName, rules: AdventureRules) -> WorldTemplate:
	return WorldTemplateLibrary.load_all(WorldTemplateLibrary.DEFAULT_DIR, rules).value[id]


## A context after `steps` ran on one attempt.
static func run(template: WorldTemplate, seed_value: int, rules: AdventureRules, steps: Array,
		attempt := 0) -> WorldGenContext:
	var ctx := WorldGenContext.new(WorldGenRequest.create(template, seed_value), rules, attempt)
	for step: WorldGenStep in steps:
		if ctx.failure.is_empty():
			step.run(ctx)
	return ctx


## The first `count` steps of the generator.
static func pipeline(count: int) -> Array:
	return [LayoutStep.new(), RegionStep.new(), TerritoryStep.new(), BorderStep.new(), NodeStep.new(), RoadStep.new(),
			ObstacleStep.new(), TerrainStep.new(), ObjectStep.new(), GuardStep.new()].slice(0, count)


## A template whose regions are `ids` at `places`, two start regions first; `links` are index pairs.
static func template(places: Array[Vector2i], links: Array[Vector2i]) -> WorldTemplate:
	var out := WorldTemplate.new()
	out.id = &"test"
	out.name = "Test"
	for i in places.size():
		var region := RegionSpec.new()
		region.id = "r%d" % i
		region.name = "Region %d" % i
		region.at = places[i]
		region.start = i + 1 if i < 2 else 0
		region.cities = 1
		region.nodes = Vector2i(3, 3)
		region.theme = &"grassland"
		region.content = &"home"
		region.guard = 1
		out.regions.append(region)
	for pair in links:
		var link := ConnectionSpec.new()
		link.from = pair.x
		link.to = pair.y
		link.guard = 1
		out.connections.append(link)
	return out


## How many tiles each value 0..count-1 has in a layer.
static func counts(layer: PackedByteArray, count: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for value in count:
		out.append(layer.count(value))
	return out


## A hand-drawn context as the territory step leaves it. Rows: A = territory 0, B = 1…, anything else = no land.
## `region_letters`: the territories of each region ("AB", "C"); regions 0 and 1 are connected with `crossings`
## crossings when there are two. Seats are the middles of the territories.
static func from_rows(rules: AdventureRules, rows: Array[String], region_letters: Array[String], crossings: int,
		seed_value := 1) -> WorldGenContext:
	var places: Array[Vector2i] = []
	for letters in region_letters:
		places.append(Vector2i(50, 50))
	var links: Array[Vector2i] = []
	if crossings > 0:
		links.append(Vector2i(0, 1))
	var made := template(places, links)
	if crossings > 0:
		made.connections[0].crossings = crossings
	var ctx := WorldGenContext.new(WorldGenRequest.create(made, seed_value), rules, 0)
	ctx.set_size(Vector2i(rows[0].length(), rows.size()))
	for region in region_letters.size():
		var plan := RegionPlan.new()
		plan.spec = made.regions[region]
		ctx.region_plans.append(plan)
		for letter in region_letters[region]:
			var territory := TerritoryPlan.new()
			territory.region = region
			var sum := Vector2i.ZERO
			var count := 0
			for y in rows.size():
				for x in rows[y].length():
					if rows[y][x] == letter:
						ctx.territory_of[ctx.index(Vector2i(x, y))] = ctx.territory_plans.size()
						ctx.region_of[ctx.index(Vector2i(x, y))] = region
						sum += Vector2i(x, y)
						count += 1
			territory.seat = sum / count
			territory.target = count
			ctx.territory_plans.append(territory)
	return ctx
