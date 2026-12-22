class_name GuardStep
extends WorldGenStep
## Places neutral guards (strategic-map-generation.md §4.4): one in every guarded crossing, then beside the most valuable
## objects of each territory, away from roads and nodes, so the roads inside a region stay free.


func run(ctx: WorldGenContext) -> void:
	for link in ctx.links:
		if link.is_crossing():
			var level := _crossing_level(ctx, link)
			if level > 0:
				link.guard_id = ctx.place_guard(link.centre, ctx.tuning.crossing_guard_strength(level), 0).id
	var no_guards := _near_roads_and_nodes(ctx)
	var by_territory: Array[Array] = []
	for i in ctx.territory_plans.size():
		by_territory.append([])
	for item in ctx.objects:
		if not ctx.rules.object_def(item.def_id).is_node():
			by_territory[item.territory].append(item)
	for i in by_territory.size():
		_guard_territory(ctx, i, by_territory[i], no_guards)


static func _crossing_level(ctx: WorldGenContext, link: TerritoryLink) -> int:
	var a := ctx.territory_plans[link.a].region
	var b := ctx.territory_plans[link.b].region
	for spec in ctx.template.connections:
		if (spec.from == a and spec.to == b) or (spec.from == b and spec.to == a):
			return spec.guard
	return 0


## A guard acts on the tiles next to it, so it must stay two tiles away.
static func _near_roads_and_nodes(ctx: WorldGenContext) -> PackedByteArray:
	var core := ctx.road.duplicate()
	for plan in ctx.territory_plans:
		core[ctx.index(ctx.entrance_of(plan.node))] = 1
	return ctx.widened(core)


static func _guard_territory(ctx: WorldGenContext, territory: int, items: Array, no_guards: PackedByteArray) -> void:
	var plan := ctx.territory_plans[territory]
	var spec := ctx.region_spec(plan.region)
	if spec.guard == 0:
		return
	var part := ctx.rules.content(spec.content).for_territory(plan.is_city)
	var left := (items.size() * part.guarded_pct + 50) / 100
	items.sort_custom(func(a: AdventureObject, b: AdventureObject) -> bool:
		var value_a := ctx.rules.object_def(a.def_id).value
		var value_b := ctx.rules.object_def(b.def_id).value
		return value_a > value_b or (value_a == value_b and a.id < b.id))
	for item: AdventureObject in items:
		if left == 0:
			return
		var cell := _guard_cell(ctx, item, no_guards)
		if cell != ctx.entrance_of(item):
			var value := ctx.rules.object_def(item.def_id).value
			ctx.place_guard(cell, ctx.tuning.object_guard_strength(spec.guard, value), item.id)
			left -= 1


## The first free tile beside the visit tile; the visit tile itself if there is none.
static func _guard_cell(ctx: WorldGenContext, item: AdventureObject, no_guards: PackedByteArray) -> Vector2i:
	var entrance := ctx.entrance_of(item)
	for dir in GridMath.DIRECTIONS:
		var cell := entrance + dir
		if ctx.is_open(cell) and ctx.occupied[ctx.index(cell)] == 0 and no_guards[ctx.index(cell)] == 0:
			return cell
	return entrance
