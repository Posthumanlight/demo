class_name ObjectStep
extends WorldGenStep
## Fills the territories with resource sites, buildings and pickups from their region's content profile. The lists of all
## start regions are rolled once, so every player starts with the same objects.

const CATEGORIES: Array[MapObjectDef.Category] = [
	MapObjectDef.Category.SITE, MapObjectDef.Category.BUILDING, MapObjectDef.Category.PICKUP]


func run(ctx: WorldGenContext) -> void:
	var finder := SiteFinder.new(ctx)
	## Place among the territories of a start region -> its objects.
	var shared: Dictionary[int, Array] = {}
	var place_in_region := 0
	for i in ctx.territory_plans.size():
		var plan := ctx.territory_plans[i]
		place_in_region = 0 if i == 0 or ctx.territory_plans[i - 1].region != plan.region else place_in_region + 1
		var spec := ctx.region_spec(plan.region)
		var part := ctx.rules.content(spec.content).for_territory(plan.is_city)
		var defs: Array[MapObjectDef] = []
		if spec.is_start() and shared.has(place_in_region):
			defs = shared[place_in_region]
		else:
			defs = _roll(ctx, part)
			if spec.is_start():
				shared[place_in_region] = defs
		for def in defs:
			if not _place(ctx, finder, i, def):
				ctx.fail("territory %s has no room for a %s" % [AdventureMapAscii.territory_name(i), def.id])
				return


## The profile's required objects and random ones up to each category's rolled number.
static func _roll(ctx: WorldGenContext, part: TerritoryContentDef) -> Array[MapObjectDef]:
	var out: Array[MapObjectDef] = []
	for category in CATEGORIES:
		var chosen: Array[MapObjectDef] = []
		for id in part.required:
			if ctx.rules.object_def(id).category == category:
				chosen.append(ctx.rules.object_def(id))
		var limits := part.count_range(category)
		var count := ctx.random.roll(limits.x, limits.y)
		# Drawn without repeats until every object of the category was used.
		var pool: Array[MapObjectDef] = []
		while chosen.size() < count:
			if pool.is_empty():
				pool = ctx.rules.objects_in(category)
				if pool.size() > chosen.size():
					pool = pool.filter(func(def: MapObjectDef) -> bool: return not chosen.has(def))
			chosen.append(pool.pop_at(ctx.random.roll(0, pool.size() - 1)))
		out.append_array(chosen)
	# The largest first, while there is still room for them.
	var order := range(out.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var area_a := out[a].size.x * out[a].size.y
		var area_b := out[b].size.x * out[b].size.y
		return area_a > area_b or (area_a == area_b and a < b))
	var sorted: Array[MapObjectDef] = []
	for i: int in order:
		sorted.append(out[i])
	return sorted


## Of some random legal spots, takes the one farthest from the territory's other objects.
static func _place(ctx: WorldGenContext, finder: SiteFinder, territory: int, def: MapObjectDef) -> bool:
	var spots := finder.spots(territory, def)
	if spots.is_empty():
		return false
	var others: Array[Vector2i] = []
	for item in ctx.objects:
		if item.territory == territory:
			others.append(item.anchor)
	var best := spots[0]
	var best_distance := -1
	for attempt in ctx.tuning.spot_tries:
		var spot := spots[ctx.random.roll(0, spots.size() - 1)]
		var nearest := 1 << 30
		for other in others:
			nearest = mini(nearest, (spot - other).length_squared())
		if nearest > best_distance:
			best_distance = nearest
			best = spot
	ctx.place_object(def, territory, best)
	return true
