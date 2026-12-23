class_name CrossingPlanner
extends RefCounted
## Chooses where an attempt's crossings go, among the legal places (strategic-map-generation.md §4.2). The nearest
## crossing is about equally far from the city of every start region, so no player reaches the border sooner. Otherwise
## the choice is random, and a second crossing of a connection lies as far from the first as possible.

var _ctx: WorldGenContext
## Per connection of the template, its legal places that can be reached from both sides.
var _usable: Array[Array] = []
## Start region -> walking distance from its city.
var _walks: Dictionary[int, TileField] = {}
## The distance that all start cities should have to their nearest crossing.
var _distance := 0


## `places` as CrossingStamp.all_places gives them; `reached`: 1 on land connected to its territory's seat.
func _init(ctx: WorldGenContext, places: Dictionary[Vector2i, Array], reached: PackedByteArray) -> void:
	_ctx = ctx
	for link in ctx.template.connections:
		var usable := []
		for stamp: CrossingStamp in places.get(Vector2i(mini(link.from, link.to), maxi(link.from, link.to)), []):
			if stamp.leads_to(ctx, reached):
				usable.append(stamp)
		_usable.append(usable)
	var finder := SiteFinder.new(ctx)
	var inland := NodeStep.distance_to_border(ctx)
	for region in ctx.region_plans.size():
		if ctx.region_spec(region).is_start():
			_walks[region] = _walk_from_home(region, reached, finder, inland)
	_distance = _common_distance()


## Cuts all crossings and links their territories, or fails the attempt.
func cut() -> void:
	var done: Array[CrossingStamp] = []
	for i in _ctx.template.connections.size():
		var link := _ctx.template.connections[i]
		var first: CrossingStamp = null
		for number in link.crossings:
			var free := _usable[i].filter(func(stamp: CrossingStamp) -> bool:
				return (first == null or not stamp.has_same_ends(first)) and done.all(
						func(other: CrossingStamp) -> bool: return not stamp.area().intersects(other.area())))
			if free.is_empty():
				_ctx.fail("no place for a %scrossing between the regions '%s' and '%s'" % [
						"" if first == null else "second ", _ctx.region_spec(link.from).id, _ctx.region_spec(link.to).id])
				return
			# Nearer places would give this player a shorter way than the others have.
			var fair := free.filter(func(stamp: CrossingStamp) -> bool:
				return _home_distances(stamp).all(func(distance: int) -> bool: return distance >= _distance))
			if not fair.is_empty():
				free = fair
			var chosen := _first_of(free) if first == null else _farthest(free, first)
			chosen.apply(_ctx)
			done.append(chosen)
			first = chosen
			_ctx.links.append(TerritoryLink.crossing(chosen.from, chosen.to, chosen.cells(), chosen.centre))


## A distance that every start region has a place for, if there is one: at least the largest of their shortest distances.
func _common_distance() -> int:
	var low := 0
	var high := 1 << 30
	for region: int in _walks:
		var nearest := 1 << 30
		var farthest := 0
		for stamps in _usable:
			for stamp: CrossingStamp in stamps:
				if region == _region(stamp.from) or region == _region(stamp.to):
					nearest = mini(nearest, _distance_from(region, stamp))
					farthest = maxi(farthest, _distance_from(region, stamp))
		if farthest > 0:
			low = maxi(low, nearest)
			high = mini(high, farthest)
	# The nearer half: the way to the farthest corner says little about the region.
	return _ctx.random.roll(low, maxi(low, (low + high) / 2)) if high < 1 << 30 else 0


## Between neutral regions any place; else the one that fits the common distance best.
func _first_of(stamps: Array) -> CrossingStamp:
	var best: CrossingStamp = stamps[_ctx.random.roll(0, stamps.size() - 1)]
	var best_error := _error(best)
	for stamp: CrossingStamp in stamps:
		if _error(stamp) < best_error:
			best = stamp
			best_error = _error(stamp)
	return best


func _error(stamp: CrossingStamp) -> int:
	var sum := 0
	for distance in _home_distances(stamp):
		sum += absi(distance - _distance)
	return sum


## Walking distance from the city of each start region the place touches.
func _home_distances(stamp: CrossingStamp) -> Array[int]:
	var out: Array[int] = []
	for region: int in [_region(stamp.from), _region(stamp.to)]:
		if _walks.has(region):
			out.append(_distance_from(region, stamp))
	return out


func _distance_from(region: int, stamp: CrossingStamp) -> int:
	var nearest := 1 << 30
	for cell in stamp.approach(_region(stamp.from) == region):
		if _walks[region].reached(cell):
			nearest = mini(nearest, _walks[region].cost_at(cell))
	return nearest


## From the entrance of the region's first city (of its first territory's node if it has none) and around its walls. The
## node step comes later, but it will choose the same spot: only the crossings change the land until then.
func _walk_from_home(region: int, reached: PackedByteArray, finder: SiteFinder, inland: TileField) -> TileField:
	var enter := PackedInt32Array()
	enter.resize(reached.size())
	for tile in reached.size():
		enter[tile] = 1 if reached[tile] == 1 and _region(_ctx.territory_of[tile]) == region else TileSearch.BLOCKED
	var home := -1
	for i in _ctx.territory_plans.size():
		if _region(i) == region and (home < 0 or (_ctx.territory_plans[i].is_city and not _ctx.territory_plans[home].is_city)):
			home = i
	var start := _ctx.territory_plans[home].seat
	var anchor := NodeStep.best_spot(_ctx, finder, inland, home)
	if anchor != NodeStep.NO_SPOT:
		var node := NodeStep.def_for(_ctx, home)
		start = node.entrance_cell(anchor)
		for cell in node.footprint(anchor):
			enter[_ctx.index(cell)] = TileSearch.BLOCKED
	return TileSearch.run(_ctx.size, enter, PackedInt32Array([_ctx.index(start)]))


func _region(territory: int) -> int:
	return _ctx.territory_plans[territory].region


static func _farthest(stamps: Array, from: CrossingStamp) -> CrossingStamp:
	var best: CrossingStamp = stamps[0]
	for stamp: CrossingStamp in stamps:
		if (stamp.centre - from.centre).length_squared() > (best.centre - from.centre).length_squared():
			best = stamp
	return best
