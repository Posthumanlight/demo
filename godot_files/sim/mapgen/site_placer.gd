class_name SitePlacer
extends RefCounted
## Places objective sites from MapGenObjectiveSlots (procedural-battle-maps.md §5.2). Statics only.
##
## BlueprintStep places the area slots (not `on_lane`) after the barriers; LaneStep places the `on_lane` slots
## after every lane is carved, once per *representative* lane: each carved lane (`ctx.lanes[i]` for the indices
## LaneStep carved itself). Under POINT that is every lane except the images of earlier lanes (lane n-1-i of lane
## i); under MIRROR it is every lane (each is its own image). The twin of a pick is always the orbit image, so
## the image lanes get their sites from the orbit and are never picked from.
##
## **Draw order**, per slot: `count = roll(count.x, count.y)` (per lane for `on_lane` slots), then for each pick
## up to MAX_TRIES draws `roll(0, n - 1)` over the slot's candidates (none when there are no candidates). A pick
## that finds no valid tile in MAX_TRIES draws is skipped and counted in `ctx.skipped_site_picks`.
##
## **Spacing:** a tile is valid when it and its images are at least `max_footprint + 3` (Chebyshev) from every
## existing site tile and at least `deploy_clearance` from every DEPLOY cell (the reserved square's half-width + 2,
## so the square never touches a zone), and its own images are that far from it (unless the tile is its own
## image). Candidates (not picks) already exclude cells whose reserved squares touch a BARRIER.
##
## **At least one site:** LaneStep calls `place_centre_fallback` after every slot; it places the centre cell when
## no slot placed anything.

const MAX_TRIES := 20
## The role of the centre fallback site (place_centre_fallback).
const CENTRE_ROLE := &"centre"


## Places the slots' picks. `lane` is the representative lane for `on_lane` slots (-1: none, such a slot has no
## candidates).
static func place(ctx: MapGenContext, slots: Array[MapGenObjectiveSlot], lane: int = -1) -> void:
	for slot in slots:
		var picks := ctx.random.roll(slot.count.x, slot.count.y)
		var cells := candidates(ctx, slot, lane)
		for _pick in picks:
			var tile := _draw_tile(ctx, cells)
			if tile.x < 0:
				ctx.skipped_site_picks += 1
				continue
			var tiles: Array[Vector2i] = [tile]
			add_sites(ctx, tiles, {tile: slot.role})


## The slot's candidate tiles, row-major: cells of the representative (west) half (x <= (W-1)/2) inside the
## depth x lateral box whose role is FREE, KEEP_OPEN or LANE and whose reserved square, and each image's, holds
## no BARRIER cell (so a site never punches a hole in a wall; blocked cells never use up a try); for `on_lane`
## slots, the cells of lane `lane`'s path inside the depth columns. Depth maps to columns by
## `x = d0 + (cx - d0) * depth / 1000`, d0 being the first column after the west zone, cx the centre column;
## lateral maps to rows `(H - 1) * lateral / 1000`.
static func candidates(ctx: MapGenContext, slot: MapGenObjectiveSlot, lane: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var size := ctx.canvas.size
	var cx := (size.x - 1) / 2
	var d0 := ctx.zone_depth()
	var x0 := d0 + (cx - d0) * slot.depth.x / 1000
	var x1 := mini(d0 + (cx - d0) * slot.depth.y / 1000, cx)
	if slot.on_lane:
		if lane < 0 or lane >= ctx.lanes.size():
			return out
		var seen := {}
		for cell: Vector2i in ctx.lanes[lane]:
			if cell.x < x0 or cell.x > x1 or seen.has(cell):
				continue
			if _allowed(ctx, cell) and _clear_of_barriers(ctx, cell):
				seen[cell] = true
				out.append(cell)
		out.sort_custom(MapSymmetry._row_major_less)
		return out
	var y0 := (size.y - 1) * slot.lateral.x / 1000
	var y1 := (size.y - 1) * slot.lateral.y / 1000
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var cell := Vector2i(x, y)
			if _allowed(ctx, cell) and _clear_of_barriers(ctx, cell):
				out.append(cell)
	return out


## The guarantee of one site (§5.2), run by LaneStep after every slot is placed: when no slot placed a site, the
## centre cell `((W-1)/2, (H-1)/2)` (its own image under POINT and MIRROR) becomes one, role `centre`, M9-style:
## no band, spacing or zone-clearance checks and no draws. It is skipped only when the tile lies in a deploy
## zone. Its reserved square is written by `add_sites`, so it never overwrites DEPLOY or BARRIER cells (the tile
## itself always becomes OBJECTIVE, so the site stands on an open tile). Sets `ctx.centre_fallback_site`.
static func place_centre_fallback(ctx: MapGenContext) -> void:
	if not ctx.sites.is_empty():
		return
	var size := ctx.canvas.size
	var tile := Vector2i((size.x - 1) / 2, (size.y - 1) / 2)
	if ctx.canvas.role_at(tile) == CellRole.DEPLOY:
		return
	var tiles: Array[Vector2i] = [tile]
	add_sites(ctx, tiles, {tile: CENTRE_ROLE})
	ctx.centre_fallback_site = not ctx.sites.is_empty()


## Adds sites at `tiles` and their images (`roles`: tile -> slot role, StringName), skipping tiles in a deploy
## zone and tiles that already are sites; writes their reserved squares as OBJECTIVE and keeps `ctx.sites`
## row-major. A reserved cell never overwrites DEPLOY or BARRIER, except the site tile itself, which always
## becomes OBJECTIVE. (Slot picks never meet a barrier here: their candidates keep the squares barrier-free.)
static func add_sites(ctx: MapGenContext, tiles: Array[Vector2i], roles: Dictionary) -> void:
	var size := ctx.canvas.size
	var taken := {}
	for site in ctx.sites:
		taken[site.cell] = true
	var all_tiles: Array[Vector2i] = []
	for tile in tiles:
		for img in ctx.symmetry.images(tile, size):
			if not all_tiles.has(img) and not taken.has(img):
				all_tiles.append(img)
				roles[img] = roles[tile]
	all_tiles.sort_custom(MapSymmetry._row_major_less)
	var added: Array[GeneratedSite] = []
	for tile in all_tiles:
		if ctx.canvas.role_at(tile) == CellRole.DEPLOY:
			continue
		var site := GeneratedSite.new()
		site.cell = tile
		site.role = roles[tile]
		site.reserved = reserved_square(ctx, tile)
		added.append(site)
	for site in added:
		for cell in site.reserved:
			var role := ctx.canvas.role_at(cell)
			if role == CellRole.DEPLOY or (role == CellRole.BARRIER and cell != site.cell):
				continue
			ctx.canvas.write_role(cell, CellRole.OBJECTIVE)
	ctx.sites.append_array(added)
	ctx.sites.sort_custom(_site_less)


## One pick: up to MAX_TRIES index draws; (-1, -1) when there is no candidate or none fits.
static func _draw_tile(ctx: MapGenContext, cells: Array[Vector2i]) -> Vector2i:
	if cells.is_empty():
		return Vector2i(-1, -1)
	for _try in MAX_TRIES:
		var tile := cells[ctx.random.roll(0, cells.size() - 1)]
		if _fits(ctx, tile):
			return tile
	return Vector2i(-1, -1)


## The tile's reserved square (side `max_footprint + 2`, clipped to the map), row-major.
static func reserved_square(ctx: MapGenContext, tile: Vector2i) -> Array[Vector2i]:
	var reach := ctx.request.max_footprint + 2
	var low := tile - Vector2i(reach / 2, reach / 2)
	var out: Array[Vector2i] = []
	for y in range(low.y, low.y + reach):
		for x in range(low.x, low.x + reach):
			var cell := Vector2i(x, y)
			if ctx.canvas.in_bounds(cell):
				out.append(cell)
	return out


## True when the reserved squares of `tile` and of its images contain no BARRIER cell.
static func _clear_of_barriers(ctx: MapGenContext, tile: Vector2i) -> bool:
	for img in ctx.symmetry.images(tile, ctx.canvas.size):
		for cell in reserved_square(ctx, img):
			if ctx.canvas.role_at(cell) == CellRole.BARRIER:
				return false
	return true


static func _fits(ctx: MapGenContext, tile: Vector2i) -> bool:
	var apart := ctx.request.max_footprint + 3
	var orbit := ctx.symmetry.images(tile, ctx.canvas.size)
	for i in orbit.size():
		var img := orbit[i]
		for j in range(i + 1, orbit.size()):
			if _chebyshev(img, orbit[j]) < apart:
				return false
		for site in ctx.sites:
			if _chebyshev(img, site.cell) < apart:
				return false
		if _near_deploy(ctx, img):
			return false
	return true


## The least Chebyshev distance a site tile keeps from every DEPLOY cell: `(max_footprint + 2) / 2 + 2`, the
## reserved square's half-width plus one clear cell.
static func deploy_clearance(ctx: MapGenContext) -> int:
	return deploy_clearance_for(ctx.request.max_footprint)


## `deploy_clearance` for a request's `max_footprint` (for tests and tools without a context).
static func deploy_clearance_for(max_footprint: int) -> int:
	return (max_footprint + 2) / 2 + 2


static func _near_deploy(ctx: MapGenContext, tile: Vector2i) -> bool:
	var r := deploy_clearance(ctx) - 1
	for y in range(tile.y - r, tile.y + r + 1):
		for x in range(tile.x - r, tile.x + r + 1):
			var cell := Vector2i(x, y)
			if ctx.canvas.in_bounds(cell) and ctx.canvas.role_at(cell) == CellRole.DEPLOY:
				return true
	return false


static func _allowed(ctx: MapGenContext, cell: Vector2i) -> bool:
	if not ctx.canvas.in_bounds(cell):
		return false
	var role := ctx.canvas.role_at(cell)
	return role == CellRole.FREE or role == CellRole.KEEP_OPEN or role == CellRole.LANE


static func _chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


static func _site_less(a: GeneratedSite, b: GeneratedSite) -> bool:
	return MapSymmetry._row_major_less(a.cell, b.cell)
