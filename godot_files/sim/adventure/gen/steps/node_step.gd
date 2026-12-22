class_name NodeStep
extends WorldGenStep
## Puts each territory's city or control node on its most interior free spot.


func run(ctx: WorldGenContext) -> void:
	var inland := _distance_to_border(ctx)
	var finder := SiteFinder.new(ctx)
	for i in ctx.territory_plans.size():
		var plan := ctx.territory_plans[i]
		var category := MapObjectDef.Category.CITY if plan.is_city else MapObjectDef.Category.CONTROL_NODE
		var def := ctx.rules.objects_in(category)[0]
		var best := Vector2i.ZERO
		var best_distance := -1
		for anchor in finder.spots(i, def):
			var distance := inland.cost_at(anchor + def.size / 2)
			if distance > best_distance:
				best_distance = distance
				best = anchor
		if best_distance < 0:
			ctx.fail("territory %s has no room for its node" % AdventureMapAscii.territory_name(i))
			return
		plan.node = ctx.place_object(def, i, best)


static func _distance_to_border(ctx: WorldGenContext) -> TileField:
	var enter := PackedInt32Array()
	enter.resize(ctx.territory_of.size())
	var is_border := ctx.border_tiles(true)
	var border := PackedInt32Array()
	for tile in ctx.territory_of.size():
		if ctx.territory_of[tile] != WorldGenContext.NONE:
			enter[tile] = 1
			if is_border[tile] == 1:
				border.append(tile)
	return TileSearch.run(ctx.size, enter, border)
