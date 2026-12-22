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
