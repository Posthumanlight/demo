extends GutTest
## SitePlacer (procedural-battle-maps.md §5.2): the slot model, candidates, spacing, draw order and lane slots.

const POINT := MapGenPreset.Symmetry.POINT
const MIRROR := MapGenPreset.Symmetry.MIRROR


func _slot(count: Vector2i, depth: Vector2i, lateral: Vector2i, on_lane: bool = false,
		role: StringName = &"objective") -> MapGenObjectiveSlot:
	return MapGenObjectiveSlot.create(count, depth, lateral, on_lane, role)


## Frame + blueprint (+ lanes) on a preset with the given slots. Small map 17x13, deploy depth 2.
func _run(slots: Array, symmetry: int = POINT, seed_value: int = 5, max_footprint: int = 1,
		barriers: Array = [], lane_count: int = 0, size_class: int = MapSizeClass.SMALL) -> MapGenContext:
	var preset := MapGenPreset.new()
	preset.id = &"t"
	preset.symmetry = symmetry
	preset.deploy_depth = 2
	preset.lanes = MapGenLanes.create(Vector2i(lane_count, lane_count), 0, 1)
	for r: Rect2i in barriers:
		preset.barriers.append(MapGenAreaRule.create(r))
	for slot: MapGenObjectiveSlot in slots:
		preset.objectives.append(slot)
	var request := MapGenRequest.new()
	request.preset = preset
	request.size_class = size_class
	request.max_footprint = max_footprint
	request.seed = seed_value
	var ctx := MapGenContext.new()
	ctx.request = request
	ctx.preset = preset
	ctx.random = MapGenRandom.new(seed_value, 0)
	FrameStep.new().run(ctx)
	BlueprintStep.new().run(ctx)
	if lane_count > 0:
		LaneStep.new().run(ctx)
	return ctx


func _cells(ctx: MapGenContext) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for s in ctx.sites:
		out.append(s.cell)
	return out


func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func test_centre_slot_gives_the_centre_cell() -> void:
	var ctx := _run([_slot(Vector2i(1, 1), Vector2i(1000, 1000), Vector2i(500, 500), false, &"centre")])
	assert_eq(_cells(ctx), [Vector2i(8, 6)] as Array[Vector2i])
	assert_eq(ctx.sites[0].role, &"centre")


func test_flank_slot_gives_the_flank_pair() -> void:
	var ctx := _run([_slot(Vector2i(1, 1), Vector2i(1000, 1000), Vector2i(250, 250))])
	assert_eq(_cells(ctx), [Vector2i(8, 3), Vector2i(8, 9)] as Array[Vector2i])


func test_random_slot_pairs_are_diagonal_under_point_and_same_row_under_mirror() -> void:
	var slot := _slot(Vector2i(1, 1), Vector2i(300, 800), Vector2i(100, 900))
	for seed_value in 20:
		var point := _run([slot], POINT, seed_value)
		assert_eq(point.sites.size(), 2, "seed %d" % seed_value)
		var a := point.sites[0].cell
		var b := point.sites[1].cell
		assert_eq(a + b, Vector2i(16, 12), "diagonal twin")
		if a.y != 6:
			assert_ne(a.y, b.y)
		var mirror := _run([slot], MIRROR, seed_value)
		assert_eq(mirror.sites.size(), 2)
		assert_eq(mirror.sites[0].cell.y, mirror.sites[1].cell.y, "same row")
		assert_eq(mirror.sites[0].cell.x + mirror.sites[1].cell.x, 16)


func test_spacing_and_zone_distance_hold_over_seeds() -> void:
	var slot := _slot(Vector2i(3, 5), Vector2i(0, 900), Vector2i(0, 1000))
	for seed_value in 50:
		for fp in [1, 2, 3]:
			var ctx := _run([slot], POINT if seed_value % 2 == 0 else MIRROR, seed_value, fp, [], 0,
					MapSizeClass.LARGE)
			var cells := _cells(ctx)
			for i in cells.size():
				for j in range(i + 1, cells.size()):
					assert_gte(_cheb(cells[i], cells[j]), fp + 3, "seed %d fp %d: %s %s" % [seed_value, fp,
							cells[i], cells[j]])
				for z: Vector2i in ctx.zones[0] + ctx.zones[1]:
					assert_gte(_cheb(cells[i], z), SitePlacer.deploy_clearance(ctx),
							"seed %d: %s next to the zone" % [seed_value, cells[i]])
				for img in ctx.symmetry.images(cells[i], ctx.canvas.size):
					assert_true(cells.has(img), "image of %s is a site" % cells[i])


func test_reserved_squares_never_touch_a_deploy_zone() -> void:
	var slot := _slot(Vector2i(3, 5), Vector2i(0, 1000), Vector2i(0, 1000))
	for fp in [1, 2, 3]:
		for seed_value in 30:
			var ctx := _run([slot], POINT if seed_value % 2 == 0 else MIRROR, seed_value, fp, [], 0,
					MapSizeClass.LARGE)
			for s in ctx.sites:
				for c in s.reserved:
					for dy in range(-1, 2):
						for dx in range(-1, 2):
							var n := c + Vector2i(dx, dy)
							if ctx.canvas.in_bounds(n):
								assert_ne(ctx.canvas.role_at(n), CellRole.DEPLOY,
										"fp %d seed %d: %s reserved cell %s touches the zone" % [fp, seed_value, s.cell, c])


func test_reserved_squares_never_overwrite_barrier_cells() -> void:
	# A barrier band right after the depth band: sites near it would otherwise punch holes in it.
	var slot := _slot(Vector2i(3, 5), Vector2i(0, 1000), Vector2i(0, 1000))
	for fp in [1, 2, 3]:
		for seed_value in 30:
			var ctx := _run([slot], POINT if seed_value % 2 == 0 else MIRROR, seed_value, fp,
					[Rect2i(350, 0, 80, 600)], 0, MapSizeClass.LARGE)
			var barrier_cells := 0
			for cell in ctx.canvas.cells():
				if ctx.canvas.role_at(cell) == CellRole.BARRIER:
					barrier_cells += 1
			assert_gt(barrier_cells, 0)
			# No site square was cut out of the band: every band cell the rect snaps to is still a barrier.
			var size := ctx.canvas.size
			for y in range(0, size.y * 600 / 1000):
				for x in range(size.x * 350 / 1000, size.x * 430 / 1000):
					var role := ctx.canvas.role_at(Vector2i(x, y))
					assert_true(role == CellRole.BARRIER, "fp %d seed %d: (%d,%d) is %d" % [fp, seed_value, x, y,
							role])


func test_candidates_keep_their_reserved_squares_clear_of_barriers() -> void:
	var slot := _slot(Vector2i(1, 1), Vector2i(0, 1000), Vector2i(0, 1000))
	for fp in [1, 2, 3]:
		var ctx := _run([slot], POINT, 3, fp, [Rect2i(350, 0, 80, 600)], 0, MapSizeClass.LARGE)
		var cands := SitePlacer.candidates(ctx, slot, -1)
		assert_gt(cands.size(), 0)
		for tile in cands:
			for img in ctx.symmetry.images(tile, ctx.canvas.size):
				for c in SitePlacer.reserved_square(ctx, img):
					assert_ne(ctx.canvas.role_at(c), CellRole.BARRIER, "fp %d: %s square holds a barrier" % [fp, tile])


func test_barrier_and_deploy_cells_are_never_candidates() -> void:
	var slot := _slot(Vector2i(1, 1), Vector2i(0, 1000), Vector2i(0, 1000))
	var ctx := _run([slot], POINT, 3, 1, [Rect2i(300, 0, 100, 1000)])
	var cands := SitePlacer.candidates(ctx, slot, -1)
	assert_gt(cands.size(), 0)
	var cx := (ctx.canvas.size.x - 1) / 2
	for c in cands:
		assert_ne(ctx.canvas.role_at(c), CellRole.BARRIER)
		assert_ne(ctx.canvas.role_at(c), CellRole.DEPLOY)
		assert_lte(c.x, cx, "representative half")
	assert_false(cands.has(Vector2i(0, 0)), "deploy cell")
	assert_false(cands.has(Vector2i(5, 3)), "barrier cell (x 5..6)")
	for i in range(1, cands.size()):
		assert_true(MapSymmetry._row_major_less(cands[i - 1], cands[i]), "row-major")


func test_empty_band_skips_and_counts() -> void:
	var slot := _slot(Vector2i(2, 2), Vector2i(0, 1000), Vector2i(0, 1000))
	var ctx := _run([slot], POINT, 3, 1, [Rect2i(0, 0, 1000, 1000)])
	assert_eq(SitePlacer.candidates(ctx, slot, -1).size(), 0)
	assert_eq(ctx.sites.size(), 0)
	assert_eq(ctx.skipped_site_picks, 2)
	var m := MapMetrics.new()
	m.skipped_site_picks = ctx.skipped_site_picks
	assert_eq(m.to_dict()["skipped_site_picks"], 2)


## The centre fallback (§5.2): the centre tile, no draws; its square keeps BARRIER and DEPLOY cells, only the tile
## itself becomes OBJECTIVE; nothing when a site exists, and nothing when the tile is in a zone.
func test_centre_fallback_places_the_centre_without_draws_or_holes() -> void:
	var slot := _slot(Vector2i(2, 2), Vector2i(0, 1000), Vector2i(0, 1000))
	var ctx := _run([slot], POINT, 3, 1, [Rect2i(0, 0, 1000, 1000)])
	assert_eq(ctx.sites.size(), 0)
	var draws := ctx.random.draws
	SitePlacer.place_centre_fallback(ctx)
	assert_eq(ctx.random.draws, draws, "no draws")
	assert_eq(_cells(ctx), [Vector2i(8, 6)] as Array[Vector2i])
	assert_eq(ctx.sites[0].role, &"centre")
	assert_true(ctx.centre_fallback_site)
	assert_eq(ctx.canvas.role_at(Vector2i(8, 6)), CellRole.OBJECTIVE, "the tile is open")
	for c in ctx.sites[0].reserved:
		if c != Vector2i(8, 6):
			assert_eq(ctx.canvas.role_at(c), CellRole.BARRIER, "%s keeps its barrier" % c)
	SitePlacer.place_centre_fallback(ctx)
	assert_eq(ctx.sites.size(), 1, "a map with a site gets no second one")

	var walled := _run([slot], POINT, 3, 1, [Rect2i(0, 0, 1000, 1000)])
	walled.canvas.write_role(Vector2i(8, 6), CellRole.DEPLOY)
	SitePlacer.place_centre_fallback(walled)
	assert_eq(walled.sites.size(), 0, "a centre in a zone is skipped")
	assert_false(walled.centre_fallback_site)


func test_empty_band_draws_only_the_count() -> void:
	var slot := _slot(Vector2i(2, 2), Vector2i(0, 1000), Vector2i(0, 1000))
	var ctx := _run([slot], POINT, 3, 1, [Rect2i(0, 0, 1000, 1000)])
	var before := ctx.random.draws
	var slots: Array[MapGenObjectiveSlot] = [slot]
	SitePlacer.place(ctx, slots)
	assert_eq(ctx.random.draws - before, 1, "the count only, no index draws")


func test_a_pick_without_room_is_skipped_after_the_tries() -> void:
	# depth 0 / lateral 0: the only candidate (2, 0) touches the deploy zone, so every try fails.
	var slot := _slot(Vector2i(1, 1), Vector2i(0, 0), Vector2i(0, 0))
	var ctx := _run([slot])
	assert_eq(SitePlacer.candidates(ctx, slot, -1), [Vector2i(2, 0)] as Array[Vector2i])
	assert_eq(ctx.sites.size(), 0)
	assert_eq(ctx.skipped_site_picks, 1)
	assert_eq(ctx.random.draws, 1 + 1 + SitePlacer.MAX_TRIES, "lane count, count, then 20 index draws")


func test_same_seed_same_sites() -> void:
	var slot := _slot(Vector2i(1, 3), Vector2i(200, 900), Vector2i(0, 1000))
	for seed_value in 10:
		var a := _run([slot], POINT, seed_value)
		var b := _run([slot], POINT, seed_value)
		assert_eq(_cells(a), _cells(b))
		assert_eq(a.skipped_site_picks, b.skipped_site_picks)


func test_count_range_is_respected() -> void:
	var slot := _slot(Vector2i(1, 3), Vector2i(200, 900), Vector2i(0, 1000))
	var seen := {}
	for seed_value in 40:
		var ctx := _run([slot], POINT, seed_value, 1, [], 0, MapSizeClass.LARGE)
		var picks := ctx.sites.size() / 2 + ctx.skipped_site_picks
		assert_between(picks, 1, 3, "seed %d" % seed_value)
		seen[picks] = true
	assert_gt(seen.size(), 1, "the count varies across seeds")


func test_on_lane_sites_lie_on_lane_cells_inside_the_depth_band() -> void:
	var slot := _slot(Vector2i(1, 2), Vector2i(300, 700), Vector2i(0, 0), true, &"lane")
	for sym in [POINT, MIRROR]:
		for seed_value in 10:
			var ctx := _run([slot], sym, seed_value, 1, [], 2, MapSizeClass.MEDIUM)
			assert_gt(ctx.sites.size(), 0, "seed %d" % seed_value)
			var cx := (ctx.canvas.size.x - 1) / 2
			var d0 := ctx.zone_depth()
			var lo := d0 + (cx - d0) * 300 / 1000
			var hi := d0 + (cx - d0) * 700 / 1000
			for s in ctx.sites:
				var on_lane := false
				for lane: Array in ctx.lanes:
					on_lane = on_lane or lane.has(s.cell)
				assert_true(on_lane, "%s on a lane path" % s.cell)
				var west := s.cell
				for img in ctx.symmetry.images(s.cell, ctx.canvas.size):
					if img.x <= cx:
						west = img
				assert_between(west.x, lo, hi, "depth band")
				assert_eq(s.role, &"lane")


func test_lane_candidates_are_that_lanes_cells() -> void:
	var slot := _slot(Vector2i(1, 1), Vector2i(0, 1000), Vector2i(0, 0), true, &"lane")
	var ctx := _run([], POINT, 4, 1, [], 3, MapSizeClass.MEDIUM)
	var cands := SitePlacer.candidates(ctx, slot, 0)
	assert_gt(cands.size(), 0)
	for c in cands:
		assert_true(ctx.lanes[0].has(c))
	assert_eq(SitePlacer.candidates(ctx, slot, -1).size(), 0, "no lane, no candidates")


func test_slot_validation() -> void:
	assert_eq(_slot(Vector2i(1, 2), Vector2i(0, 1000), Vector2i(0, 1000)).validate().size(), 0)
	assert_gt(_slot(Vector2i(-1, 2), Vector2i(0, 1000), Vector2i(0, 1000)).validate().size(), 0)
	assert_gt(_slot(Vector2i(3, 2), Vector2i(0, 1000), Vector2i(0, 1000)).validate().size(), 0)
	assert_gt(_slot(Vector2i(1, 1), Vector2i(600, 400), Vector2i(0, 1000)).validate().size(), 0)
	assert_gt(_slot(Vector2i(1, 1), Vector2i(0, 1000), Vector2i(0, 1001)).validate().size(), 0)
	assert_gt(_slot(Vector2i(1, 1), Vector2i(0, 1000), Vector2i(-1, 5)).validate().size(), 0)
	var empty_role := _slot(Vector2i(1, 1), Vector2i(0, 1000), Vector2i(0, 1000), false, &"")
	assert_gt(empty_role.validate().size(), 0)
