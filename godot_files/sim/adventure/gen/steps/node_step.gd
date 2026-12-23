class_name NodeStep
extends WorldGenStep
## Puts each territory's city or control node on its most interior free spot.

const NO_SPOT := Vector2i(-1, -1)


func run(ctx: WorldGenContext) -> void:
	var inland := distance_to_border(ctx)
	var finder := SiteFinder.new(ctx)
	for i in ctx.territory_plans.size():
		var anchor := best_spot(ctx, finder, inland, i)
		if anchor == NO_SPOT:
			ctx.fail("territory %s has no room for its node" % AdventureMapAscii.territory_name(i))
			return
		ctx.territory_plans[i].node = ctx.place_object(def_for(ctx, i), i, anchor)


static func def_for(ctx: WorldGenContext, territory: int) -> MapObjectDef:
	return ctx.rules.objects_in(MapObjectDef.Category.CITY if ctx.territory_plans[territory].is_city
			else MapObjectDef.Category.CONTROL_NODE)[0]


## Where the territory's node goes as the land is now (its anchor), or NO_SPOT.
static func best_spot(ctx: WorldGenContext, finder: SiteFinder, inland: TileField, territory: int) -> Vector2i:
	var def := def_for(ctx, territory)
	var best := NO_SPOT
	var best_distance := -1
	for anchor in finder.spots(territory, def):
		var distance := inland.cost_at(anchor + def.size / 2)
		if distance > best_distance:
			best_distance = distance
			best = anchor
	return best


## Steps from each open tile to the nearest border of its territory.
static func distance_to_border(ctx: WorldGenContext) -> TileField:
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
