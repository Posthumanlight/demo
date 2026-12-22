class_name BorderStep
extends WorldGenStep
## Decides which territories are linked, raises ridges between the others and cuts the crossings between regions
## (strategic-map-generation.md §4.1-§4.2). Afterwards the declared links are exactly the pairs of territories that touch.


func run(ctx: WorldGenContext) -> void:
	var borders := Borders.new(ctx)
	_link_regions(ctx, borders)
	if not ctx.failure.is_empty():
		return
	var places := CrossingStamp.all_places(ctx)
	_raise_ridges(ctx, borders)
	_cut_crossings(ctx, places)
	if ctx.failure.is_empty():
		_drop_loose_land(ctx)
		_check_links(ctx)


## Open links inside each region: a random tree that joins all its territories, plus most other candidates.
func _link_regions(ctx: WorldGenContext, borders: Borders) -> void:
	var candidates: Array[Vector2i] = []
	for pair in borders.sorted_pairs():
		if borders.same_region(pair) and borders.length(pair) >= ctx.tuning.min_contact:
			candidates.append(pair)
	for i in range(candidates.size() - 1, 0, -1):
		var other := ctx.random.roll(0, i)
		var swapped := candidates[i]
		candidates[i] = candidates[other]
		candidates[other] = swapped
	var group := PackedInt32Array(range(ctx.territory_plans.size()))
	var linked: Array[Vector2i] = []
	for pair in candidates:
		var joins := group[pair.x] != group[pair.y]
		if not joins and not ctx.random.chance(ctx.tuning.link_pct):
			continue
		linked.append(pair)
		var old := group[pair.y]
		for i in group.size():
			if group[i] == old:
				group[i] = group[pair.x]
	linked.sort()
	for pair in linked:
		ctx.links.append(TerritoryLink.open(pair.x, pair.y))
	for i in ctx.territory_plans.size():
		for j in i:
			if group[i] != group[j] and ctx.territory_plans[i].region == ctx.territory_plans[j].region:
				ctx.fail("region '%s' can't be linked together" % ctx.region_spec(ctx.territory_plans[i].region).id)
				return


## Blocks one side of every unlinked border inside a region (the side with more land to spare) and both sides of every
## border between regions, so that not even a diagonal step leads across.
func _raise_ridges(ctx: WorldGenContext, borders: Borders) -> void:
	var walled_side: Dictionary[Vector2i, int] = {}
	for pair in borders.sorted_pairs():
		if borders.same_region(pair):
			walled_side[pair] = pair.x if borders.surplus(pair.x) >= borders.surplus(pair.y) else pair.y
	for link in ctx.links:
		walled_side.erase(Vector2i(link.a, link.b))
	for i in borders.tiles.size():
		var own := borders.owners[i]
		var pair := Vector2i(mini(own, borders.others[i]), maxi(own, borders.others[i]))
		if not borders.same_region(pair) or walled_side.get(pair, -1) == own:
			ctx.territory_of[borders.tiles[i]] = WorldGenContext.NONE


func _cut_crossings(ctx: WorldGenContext, places: Dictionary[Vector2i, Array]) -> void:
	var reached := _connected_land(ctx)
	var cut: Array[CrossingStamp] = []
	for link in ctx.template.connections:
		var usable: Array[CrossingStamp] = []
		for stamp: CrossingStamp in places.get(Vector2i(mini(link.from, link.to), maxi(link.from, link.to)), []):
			if _leads_somewhere(ctx, stamp, reached):
				usable.append(stamp)
		var first: CrossingStamp = null
		for number in link.crossings:
			var free := usable.filter(func(stamp: CrossingStamp) -> bool:
				return cut.all(func(other: CrossingStamp) -> bool: return not stamp.area().intersects(other.area())))
			if first != null:
				free = free.filter(func(stamp: CrossingStamp) -> bool: return not stamp.has_same_ends(first))
			if free.is_empty():
				ctx.fail("no place for a %scrossing between the regions '%s' and '%s'" % ["" if first == null else "second ",
						ctx.region_spec(link.from).id, ctx.region_spec(link.to).id])
				return
			var chosen: CrossingStamp = free[ctx.random.roll(0, free.size() - 1)] if first == null \
					else _farthest(free, first)
			chosen.apply(ctx)
			cut.append(chosen)
			first = chosen
			ctx.links.append(TerritoryLink.crossing(chosen.from, chosen.to, chosen.cells(), chosen.centre))


## Whether both ends open onto land that is connected to their territory's seat.
static func _leads_somewhere(ctx: WorldGenContext, stamp: CrossingStamp, reached: PackedByteArray) -> bool:
	for at_start: bool in [true, false]:
		if not stamp.approach(at_start).any(func(cell: Vector2i) -> bool: return reached[ctx.index(cell)] == 1):
			return false
	return true


static func _farthest(stamps: Array[CrossingStamp], from: CrossingStamp) -> CrossingStamp:
	var best := stamps[0]
	for stamp in stamps:
		if (stamp.centre - from.centre).length_squared() > (best.centre - from.centre).length_squared():
			best = stamp
	return best


## Flood from the seats; a seat that a ridge covered moves to the nearest open tile of its territory.
func _connected_land(ctx: WorldGenContext) -> PackedByteArray:
	var seeds := PackedInt32Array()
	for i in ctx.territory_plans.size():
		ctx.move_seat_to_open_land(i)
		seeds.append(ctx.index(ctx.territory_plans[i].seat))
	return TerritoryFlood.run(ctx.size, ctx.territory_of, seeds)


## Land that ridges cut off from its seat becomes impassable.
func _drop_loose_land(ctx: WorldGenContext) -> void:
	var reached := _connected_land(ctx)
	for tile in reached.size():
		if reached[tile] == 0:
			ctx.territory_of[tile] = WorldGenContext.NONE


## Ridges can use up a short border, or cut a crossing off; then the links no longer match the tiles.
func _check_links(ctx: WorldGenContext) -> void:
	var contacts := AdventureMapGraph.contacts(ctx.size, ctx.territory_of)
	for link in ctx.links:
		if not contacts.has(Vector2i(link.a, link.b)) \
				or not link.cells.all(func(cell: Vector2i) -> bool: return ctx.is_open(cell)):
			ctx.fail("the ridges cut the link between %s and %s" % [
					AdventureMapAscii.territory_name(link.a), AdventureMapAscii.territory_name(link.b)])
			return


## Which tiles touch another territory, as the territory step left them.
class Borders:
	## One entry per tile and neighbouring territory, row-major.
	var tiles := PackedInt32Array()
	var owners := PackedInt32Array()
	var others := PackedInt32Array()

	var _ctx: WorldGenContext
	## (territory, neighbour) -> tiles of the first that touch the second.
	var _touching: Dictionary[Vector2i, int] = {}

	func _init(ctx: WorldGenContext) -> void:
		_ctx = ctx
		var width := ctx.size.x
		var is_border := ctx.border_tiles(false)
		for tile in ctx.territory_of.size():
			if is_border[tile] == 0:
				continue
			var own := ctx.territory_of[tile]
			var x := tile % width
			var y := tile / width
			var found := PackedInt32Array()
			for ny in range(maxi(y - 1, 0), mini(y + 2, ctx.size.y)):
				for nx in range(maxi(x - 1, 0), mini(x + 2, width)):
					var other := ctx.territory_of[ny * width + nx]
					if other != own and other != WorldGenContext.NONE and not found.has(other):
						found.append(other)
			for other in found:
				tiles.append(tile)
				owners.append(own)
				others.append(other)
				_touching[Vector2i(own, other)] = _touching.get(Vector2i(own, other), 0) + 1

	## Touching pairs, lower territory first.
	func sorted_pairs() -> Array[Vector2i]:
		var out: Array[Vector2i] = []
		for pair in _touching:
			if pair.x < pair.y:
				out.append(pair)
		out.sort()
		return out

	## Tiles along the border, on its shorter side.
	func length(pair: Vector2i) -> int:
		return mini(_touching[pair], _touching[Vector2i(pair.y, pair.x)])

	func same_region(pair: Vector2i) -> bool:
		return _ctx.territory_plans[pair.x].region == _ctx.territory_plans[pair.y].region

	## Land relative to the territory's target.
	func surplus(territory: int) -> int:
		return _ctx.territory_of.count(territory) * 1000 / _ctx.territory_plans[territory].target
