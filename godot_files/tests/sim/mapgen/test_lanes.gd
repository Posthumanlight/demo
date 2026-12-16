extends GutTest
## LaneStep (procedural-battle-maps.md §5.3): noisy lanes between the exits, barrier crossings with gaps, choke
## lines and lane (`on_lane`) sites.

const POINT := MapGenPreset.Symmetry.POINT
const MIRROR := MapGenPreset.Symmetry.MIRROR


## A preset with the given lanes; `barriers` is an Array of permille Rect2i, `objectives` of MapGenObjectiveSlot.
func _preset(symmetry: int, lanes: MapGenLanes, chokes: MapGenChokes = null, barriers: Array = [],
		objectives: Array = []) -> MapGenPreset:
	var preset := MapGenPreset.new()
	preset.id = &"t"
	preset.symmetry = symmetry
	preset.deploy_depth = 2
	preset.lanes = lanes
	preset.chokes = chokes
	for r: Rect2i in barriers:
		preset.barriers.append(MapGenAreaRule.create(r))
	for slot: MapGenObjectiveSlot in objectives:
		preset.objectives.append(slot)
	return preset


## The chokepoints shape: two full-height barrier bands, three lanes, keep_big_route.
func _chokepoints(symmetry: int = POINT, per_lane: int = 0, narrow_ok: bool = true) -> MapGenPreset:
	var lanes := MapGenLanes.create(Vector2i(3, 3), 0, 1)
	lanes.narrow_lanes_ok = narrow_ok
	return _preset(symmetry, lanes, MapGenChokes.create(per_lane, Vector2i(1, 2), true),
			[Rect2i(300, 0, 100, 1000), Rect2i(600, 0, 100, 1000)])


func _ctx(preset: MapGenPreset, size_class: int, max_footprint: int, seed_value: int) -> MapGenContext:
	var request := MapGenRequest.new()
	request.preset = preset
	request.size_class = size_class
	request.max_footprint = max_footprint
	request.seed = seed_value
	var ctx := MapGenContext.new()
	ctx.request = request
	ctx.preset = preset
	ctx.random = MapGenRandom.new(seed_value, 0)
	return ctx


func _run(preset: MapGenPreset, size_class: int, max_footprint: int, seed_value: int) -> MapGenContext:
	var ctx := _ctx(preset, size_class, max_footprint, seed_value)
	FrameStep.new().run(ctx)
	BlueprintStep.new().run(ctx)
	LaneStep.new().run(ctx)
	return ctx


func _carved(ctx: MapGenContext, cell: Vector2i) -> bool:
	var role := ctx.canvas.role_at(cell)
	return role != CellRole.FREE and role != CellRole.BARRIER


func _open(ctx: MapGenContext, cell: Vector2i) -> bool:
	return ctx.canvas.role_at(cell) != CellRole.BARRIER


## A `size`×`size` footprint anchored at `anchor` lies in bounds on cells that pass `ok`.
func _fits(ctx: MapGenContext, anchor: Vector2i, size: int, ok: Callable) -> bool:
	for dy in size:
		for dx in size:
			var c := anchor + Vector2i(dx, dy)
			if not ctx.canvas.in_bounds(c) or not ok.call(ctx, c):
				return false
	return true


## Anchors a `size` footprint reaches from `starts` with 8-way steps and no corner cutting (both orthogonal
## corner anchors must fit too), on cells that pass `ok`.
func _reach(ctx: MapGenContext, starts: Array, size: int, ok: Callable) -> Dictionary:
	var seen := {}
	var queue: Array[Vector2i] = []
	for s: Vector2i in starts:
		if _fits(ctx, s, size, ok) and not seen.has(s):
			seen[s] = true
			queue.append(s)
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for dir in GridMath.DIRECTIONS:
			var to := at + dir
			if seen.has(to) or not _fits(ctx, to, size, ok):
				continue
			if dir.x != 0 and dir.y != 0:
				if not _fits(ctx, at + Vector2i(dir.x, 0), size, ok) \
						or not _fits(ctx, at + Vector2i(0, dir.y), size, ok):
					continue
			seen[to] = true
			queue.append(to)
	return seen


func _other(ctx: MapGenContext, cell: Vector2i) -> Vector2i:
	for img in ctx.symmetry.images(cell, ctx.canvas.size):
		if img != cell:
			return img
	return cell


## Contiguous non-BARRIER cells through `cell` along `axis` (the cell counts).
func _extent(ctx: MapGenContext, cell: Vector2i, axis: Vector2i) -> int:
	var n := 1
	for sign_value in [-1, 1]:
		var c: Vector2i = cell + axis * sign_value
		while ctx.canvas.in_bounds(c) and _open(ctx, c):
			n += 1
			c += axis * sign_value
	return n


## Columns that the blueprint makes fully BARRIER (the full-height bands), before any lane is carved.
func _band_columns(preset: MapGenPreset, size_class: int, max_footprint: int) -> Array[int]:
	var ctx := _ctx(preset, size_class, max_footprint, 1)
	FrameStep.new().run(ctx)
	BlueprintStep.new().run(ctx)
	var out: Array[int] = []
	var size := ctx.canvas.size
	for x in size.x:
		var full := true
		for y in size.y:
			if ctx.canvas.role_at(Vector2i(x, y)) != CellRole.BARRIER:
				full = false
		if full:
			out.append(x)
	return out


func _configs() -> Array:
	return [
		[_preset(POINT, MapGenLanes.create(Vector2i(3, 3), 1, 2)), MapSizeClass.LARGE, 1],
		[_preset(MIRROR, MapGenLanes.create(Vector2i(2, 2), 1, 1)), MapSizeClass.MEDIUM, 2],
		[_preset(POINT, MapGenLanes.create(Vector2i(2, 2), 1, 1), null, [Rect2i(250, 250, 500, 500)]),
				MapSizeClass.MEDIUM, 2],
		[_chokepoints(POINT, 1), MapSizeClass.SMALL, 3],
		[_chokepoints(MIRROR, 1), MapSizeClass.LARGE, 1],
	]


func test_lanes_connect_their_exits() -> void:
	for config: Array in _configs():
		for seed_value in range(1, 6):
			var ctx := _run(config[0], config[1], config[2], seed_value)
			assert_eq(ctx.lanes.size(), ctx.lane_count)
			for i in ctx.lane_count:
				# Lane i runs to the opposite exit: the slot-1 exit in its row.
				var from: Vector2i = ctx.exits[0][i]
				var to: Vector2i = ctx.exits[1][i] if config[0].symmetry == MIRROR \
						else ctx.exits[1][ctx.lane_count - 1 - i]
				assert_eq(to.y, from.y)
				var reached := _reach(ctx, [from], 1, _carved)
				assert_true(reached.has(to), "seed %d lane %d: %s reaches %s over carved cells"
						% [seed_value, i, from, to])
				var path: Array = ctx.lanes[i]
				assert_eq(path[0], from)
				assert_eq(path[path.size() - 1], to)
				for k in range(1, path.size()):
					assert_true(GridMath.is_step(path[k] - path[k - 1]), "lane %d step %d" % [i, k])


func test_lanes_pair_up_under_the_symmetry() -> void:
	# POINT: lane n-1-i is lane i's image walked back, the middle lane its own; MIRROR: every lane is its own.
	for sym in [POINT, MIRROR]:
		var ctx := _run(_preset(sym, MapGenLanes.create(Vector2i(3, 3), 0, 2)), MapSizeClass.LARGE, 1, 9)
		for i in 3:
			var j := 2 - i if sym == POINT else i
			var path: Array = ctx.lanes[i]
			var other: Array = ctx.lanes[j]
			assert_eq(path.size(), other.size())
			for k in path.size():
				assert_eq(_other(ctx, path[k]), other[other.size() - 1 - k], "lane %d cell %d" % [i, k])


func test_roles_stay_symmetric() -> void:
	for config: Array in _configs():
		for seed_value in range(1, 4):
			var ctx := _run(config[0], config[1], config[2], seed_value)
			var lane_cells := 0
			for cell in ctx.canvas.cells():
				var role := ctx.canvas.role_at(cell)
				if role == CellRole.LANE:
					lane_cells += 1
				for img in ctx.symmetry.images(cell, ctx.canvas.size):
					assert_eq(ctx.canvas.role_at(img), role, "orbit of %s (seed %d)" % [cell, seed_value])
			assert_gt(lane_cells, 0)


func test_brush_is_at_least_max_footprint() -> void:
	var cases := [
		[MapSizeClass.SMALL, 3, 0, POINT],
		[MapSizeClass.MEDIUM, 2, 1, MIRROR],
		[MapSizeClass.LARGE, 1, 0, POINT],
	]
	for c: Array in cases:
		for seed_value in range(1, 5):
			var max_footprint: int = c[1]
			var preset := _preset(c[3], MapGenLanes.create(Vector2i(1, 3), c[2], 2))
			var ctx := _run(preset, c[0], max_footprint, seed_value)
			var width: int = max_footprint + c[2]
			var low := Vector2i((width - 1) / 2, (width - 1) / 2)
			var probe_low := Vector2i((max_footprint - 1) / 2, (max_footprint - 1) / 2)
			for i in ctx.lane_count:
				var start: Vector2i = ctx.lanes[i][0] - probe_low
				var goal: Vector2i = ctx.lanes[i][ctx.lanes[i].size() - 1] - probe_low
				assert_true(_reach(ctx, [start], max_footprint, _carved).has(goal),
						"seed %d lane %d: a %dx%d probe follows the lane" % [seed_value, i, max_footprint, max_footprint])
				for cell: Vector2i in ctx.lanes[i]:
					for dy in width:
						for dx in width:
							var b := cell - low + Vector2i(dx, dy)
							if ctx.canvas.in_bounds(b):
								assert_true(_carved(ctx, b), "brush cell %s of %s (seed %d)"
										% [b, cell, seed_value])


func test_barrier_crossing_gaps_are_the_rolled_width() -> void:
	var lanes := MapGenLanes.create(Vector2i(3, 3), 0, 0)
	lanes.narrow_lanes_ok = true
	var preset := _preset(MIRROR, lanes, MapGenChokes.create(0, Vector2i(1, 3)), [Rect2i(450, 0, 100, 1000)])
	var widths := {}
	var band := _band_columns(preset, MapSizeClass.MEDIUM, 1)
	assert_eq(band, [9, 10, 11] as Array[int])
	for seed_value in range(1, 9):
		var ctx := _run(preset, MapSizeClass.MEDIUM, 1, seed_value)
		assert_eq(ctx.choke_gaps.size(), 3)
		for i in 3:
			var gap: int = ctx.choke_gaps[i]
			widths[gap] = true
			assert_between(gap, 1, 3)
			var crossings := 0
			for cell: Vector2i in ctx.lanes[i]:
				if band.has(cell.x):
					crossings += 1
					assert_eq(_extent(ctx, cell, Vector2i(0, 1)), gap,
							"seed %d lane %d gap at %s" % [seed_value, i, cell])
			assert_eq(crossings, band.size(), "lane %d crosses the band once, straight" % i)
	assert_gt(widths.size(), 1, "several widths rolled over the seeds")


func test_keep_big_route_widens_the_middle_lane_gap() -> void:
	var band := _band_columns(_chokepoints(), MapSizeClass.SMALL, 3)
	assert_eq(band, [5, 6, 10, 11] as Array[int], "two bands, two columns each")
	for seed_value in range(1, 6):
		var ctx := _run(_chokepoints(), MapSizeClass.SMALL, 3, seed_value)
		assert_eq(ctx.choke_gaps[1], 3, "max(roll, max_footprint 3)")
		assert_between(ctx.choke_gaps[0], 1, 2)
		assert_eq(ctx.choke_gaps[2], ctx.choke_gaps[0], "lane 2 is lane 0's image")
		for i in 3:
			for cell: Vector2i in ctx.lanes[i]:
				if band.has(cell.x):
					assert_eq(_extent(ctx, cell, Vector2i(0, 1)), _expected_gap(ctx, cell, ctx.choke_gaps[i]),
							"seed %d lane %d crossing at %s" % [seed_value, i, cell])
	# max_footprint 2: the middle lane's band gaps are off the centre, so they stay exactly 2 (no +1).
	var large_band := _band_columns(_chokepoints(), MapSizeClass.LARGE, 2)
	for seed_value in range(1, 6):
		var ctx := _run(_chokepoints(), MapSizeClass.LARGE, 2, seed_value)
		assert_eq(ctx.choke_gaps[1], 2)
		var crossings := 0
		for cell: Vector2i in ctx.lanes[1]:
			if large_band.has(cell.x):
				crossings += 1
				assert_eq(_extent(ctx, cell, Vector2i(0, 1)), 2, "seed %d middle crossing at %s" % [seed_value, cell])
		assert_eq(crossings, large_band.size())


## The width a gap of `gap` centred on `centre` (across a lane running along x) must have: +1 when even and the
## symmetry reverses the column through a fixed centre (the POINT centre), else exactly `gap`.
func _expected_gap(ctx: MapGenContext, centre: Vector2i, gap: int) -> int:
	if gap % 2 == 0 and _other(ctx, centre + Vector2i(0, 1)) == centre - Vector2i(0, 1):
		return gap + 1
	return gap


func test_a_gap_centred_on_the_point_centre_is_symmetric() -> void:
	# Ruling: a gap centred on a cell the symmetry fixes (and reverses the gap's line through) must be symmetric,
	# so an even gap there becomes gap + 1. Only there: ctx.choke_gaps keeps the rolled width.
	var lanes := MapGenLanes.create(Vector2i(1, 1), 0, 0)
	lanes.narrow_lanes_ok = true
	var crossing := _preset(POINT, lanes, MapGenChokes.create(0, Vector2i(2, 2), true), [Rect2i(450, 0, 100, 1000)])
	var band := _band_columns(crossing, MapSizeClass.MEDIUM, 2)
	assert_eq(band, [9, 10, 11] as Array[int])
	var ctx := _run(crossing, MapSizeClass.MEDIUM, 2, 1)
	assert_eq(ctx.choke_gaps, [2] as Array[int], "max(2, max_footprint 2)")
	var measured: Array[int] = []
	for cell: Vector2i in ctx.lanes[0]:
		if band.has(cell.x):
			measured.append(_extent(ctx, cell, Vector2i(0, 1)))
	# The whole crossing run touches the centre, so every cell of it gets the odd width: the openings line up.
	assert_eq(measured, [3, 3, 3] as Array[int], "a crossing run through the centre is odd all along")
	# keep_big_route: a 2x2 gets through that crossing (no corner cutting), along the lane's rows.
	var west := Vector2i(band[0] - 2, 6)
	var east := Vector2i(band[band.size() - 1] + 1, 6)
	var reached := _reach(ctx, [west], 2, _open)
	assert_true(reached.has(east), "a 2x2 probe crosses the centre band from %s to %s" % [west, east])
	# A choke line through the centre: the same rule (the orbit write must not close a gap cell).
	# One site pair in the top-left / bottom-right corners, so the centre fallback (a site at the centre, which a
	# choke line never crosses) stays out of the way.
	var corner := MapGenObjectiveSlot.create(Vector2i(1, 1), Vector2i(500, 600), Vector2i(0, 100))
	var line := _preset(POINT, lanes, MapGenChokes.create(1, Vector2i(1, 2), true), [], [corner])
	for seed_value in range(1, 4):
		var c := _run(line, MapSizeClass.MEDIUM, 2, seed_value)
		var centre := Vector2i(10, 7)
		assert_false(c.centre_fallback_site, "seed %d: the corner pair is placed" % seed_value)
		assert_eq(c.choke_gaps, [2] as Array[int])
		assert_eq(c.canvas.role_at(centre + Vector2i(0, -2)), CellRole.BARRIER, "the line runs through the centre")
		assert_eq(c.canvas.role_at(centre + Vector2i(0, 2)), CellRole.BARRIER)
		assert_eq(_extent(c, centre, Vector2i(0, 1)), 3, "seed %d: centre gap" % seed_value)


func test_without_narrow_lanes_every_gap_fits_max_footprint() -> void:
	for seed_value in range(1, 4):
		var ctx := _run(_chokepoints(POINT, 0, false), MapSizeClass.MEDIUM, 2, seed_value)
		for gap in ctx.choke_gaps:
			assert_gte(gap, 2)


func test_max_footprint_3_on_a_small_map_keeps_one_big_route() -> void:
	# Review Focus 1: deploy depth >= 3, brush >= 3, big-route gap >= 3, and a 3x3 crosses both bands.
	for seed_value in range(1, 6):
		var ctx := _run(_chokepoints(), MapSizeClass.SMALL, 3, seed_value)
		assert_eq(ctx.canvas.size, Vector2i(17, 13))
		assert_eq(ctx.zones[0].size(), 3 * 13)
		assert_gte(ctx.choke_gaps[1], 3)
		var starts: Array = []
		for y in 11:
			starts.append(Vector2i(0, y))
		var reached := _reach(ctx, starts, 3, _open)
		var crossed := false
		for y in 11:
			if reached.has(Vector2i(14, y)):
				crossed = true
		assert_true(crossed, "seed %d: a 3x3 probe crosses both bands" % seed_value)


func test_choke_lines_have_the_rolled_gap() -> void:
	var mirror := _preset(MIRROR, MapGenLanes.create(Vector2i(2, 2), 2, 0), MapGenChokes.create(1, Vector2i(1, 2)))
	mirror.lanes.narrow_lanes_ok = true
	# POINT, three lanes, keep_big_route: the middle gap is max(roll, 2) = 2, and 3 only where a line sits on the
	# centre.
	var point := _preset(POINT, MapGenLanes.create(Vector2i(3, 3), 0, 0), MapGenChokes.create(1, Vector2i(1, 2), true))
	point.lanes.narrow_lanes_ok = true
	var cases := [[mirror, MapSizeClass.MEDIUM, 1], [point, MapSizeClass.LARGE, 2]]
	for case: Array in cases:
		for seed_value in range(1, 6):
			_check_choke_lines(_run(case[0], case[1], case[2], seed_value), case[2], seed_value)


func _check_choke_lines(ctx: MapGenContext, max_footprint: int, seed_value: int) -> void:
	if ctx.symmetry is PointSymmetry:
		assert_eq(ctx.choke_gaps[1], 2, "middle gap: max(roll, max_footprint 2)")
		assert_gte(ctx.choke_gaps[1], max_footprint)
	for i in ctx.lane_count:
		var path: Array = ctx.lanes[i]
		var gap: int = ctx.choke_gaps[i]
		var lines := 0
		# The lanes run straight along their rows (wiggle 0), so a choke line is a vertical BARRIER segment; it
		# closes the column right next to the lane's gap.
		for k in path.size():
			var cell: Vector2i = path[k]
			var has_line := false
			for dy in range(-gap / 2 - 1, gap / 2 + 2):
				var c := cell + Vector2i(0, dy)
				if ctx.canvas.in_bounds(c) and ctx.canvas.role_at(c) == CellRole.BARRIER:
					has_line = true
			if has_line:
				lines += 1
				assert_eq(_extent(ctx, cell, Vector2i(0, 1)), _expected_gap(ctx, cell, gap),
						"seed %d lane %d line at %s" % [seed_value, i, cell])
		# The line and its image: on the lane itself when the lane is its own image (one line when it sits on the
		# meeting cell), else on the image lane.
		assert_between(lines, 1, 2, "seed %d lane %d: one choke line and its image" % [seed_value, i])


func test_lanes_are_apart_at_their_midpoints() -> void:
	var cases := [
		[POINT, MapSizeClass.MEDIUM, 1, Vector2i(2, 2)],
		[MIRROR, MapSizeClass.MEDIUM, 2, Vector2i(2, 2)],
		[POINT, MapSizeClass.LARGE, 1, Vector2i(3, 3)],
		[MIRROR, MapSizeClass.LARGE, 1, Vector2i(3, 3)],
	]
	for c: Array in cases:
		for seed_value in range(1, 6):
			var ctx := _run(_preset(c[0], MapGenLanes.create(c[3], 0, 2)), c[1], c[2], seed_value)
			for i in ctx.lane_count:
				for j in range(i + 1, ctx.lane_count):
					var a: Vector2i = ctx.lanes[i][ctx.lanes[i].size() / 2]
					var b: Vector2i = ctx.lanes[j][ctx.lanes[j].size() / 2]
					var d := maxi(absi(a.x - b.x), absi(a.y - b.y))
					assert_gte(d, 2, "seed %d lanes %d/%d midpoints %s %s" % [seed_value, i, j, a, b])


func test_same_seed_same_lanes() -> void:
	for config: Array in _configs():
		var a := _run(config[0], config[1], config[2], 42)
		var b := _run(config[0], config[1], config[2], 42)
		assert_eq(a.lanes, b.lanes)
		assert_eq(a.choke_gaps, b.choke_gaps)
		assert_eq(a.canvas._roles, b.canvas._roles)
		assert_eq(a.random.draws, b.random.draws)
	var c := _run(_chokepoints(), MapSizeClass.LARGE, 1, 1)
	var d := _run(_chokepoints(), MapSizeClass.LARGE, 1, 2)
	assert_ne(c.canvas._roles, d.canvas._roles, "different seeds, different lanes")


func test_carve_lane_works_on_a_fresh_context() -> void:
	var preset := _preset(POINT, MapGenLanes.create(Vector2i(1, 1)))
	var ctx := _ctx(preset, MapSizeClass.MEDIUM, 2, 3)
	FrameStep.new().run(ctx)
	BlueprintStep.new().run(ctx)
	var from: Vector2i = ctx.exits[0][0]
	var to: Vector2i = ctx.exits[1][0]
	var waypoint := Vector2i(6, 2)
	var path := LaneStep.new().carve_lane(ctx, from, to, 2, [waypoint])
	assert_eq(path[0], from)
	assert_eq(path[path.size() - 1], to)
	assert_true(path.has(waypoint))
	for k in range(1, path.size()):
		assert_true(GridMath.is_step(path[k] - path[k - 1]))
	for cell in path:
		assert_true(_carved(ctx, cell))
		assert_true(_carved(ctx, _other(ctx, cell)), "image of %s carved" % cell)
	assert_eq(ctx.canvas.role_at(from), CellRole.DEPLOY, "DEPLOY stays DEPLOY")
	# A 2x2 anchored on the path (brush anchoring: the path cell is the brush's top-left for width 2) follows
	# the whole lane, diagonal steps included (no corner cutting).
	assert_true(_reach(ctx, [from], 2, _carved).has(to), "a 2x2 follows the lane")


## One site per lane, picked on the lane's cells at the middle depth.
func _lane_slot() -> MapGenObjectiveSlot:
	return MapGenObjectiveSlot.create(Vector2i(1, 1), Vector2i(500, 500), Vector2i(0, 1000), true, &"lane")


func test_lane_sites_are_images_on_lane_cells() -> void:
	for sym in [POINT, MIRROR]:
		var preset := _preset(sym, MapGenLanes.create(Vector2i(2, 2), 0, 1), null, [],
				[_lane_slot()])
		var ctx := _run(preset, MapSizeClass.MEDIUM, 2, 7)
		var tiles: Array[Vector2i] = []
		for s in ctx.sites:
			assert_eq(s.role, &"lane")
			tiles.append(s.cell)
			for c in s.reserved:
				assert_eq(ctx.canvas.role_at(c), CellRole.OBJECTIVE)
			assert_eq(s.reserved.size(), 16, "(max_footprint + 2)^2 square")
		# One pick per carved lane plus its image: under POINT lane 0 only (lane 1 is its image), under MIRROR
		# lane 0 and lane 1 each (their own images are the same tile when on the axis).
		assert_eq(tiles.size() + 2 * ctx.skipped_site_picks, 2 if sym == POINT else 4)
		assert_gt(tiles.size(), 0)
		for t in tiles:
			var on_a_lane := false
			for lane: Array in ctx.lanes:
				on_a_lane = on_a_lane or lane.has(t)
			assert_true(on_a_lane, "%s lies on a lane path" % t)
		for t in tiles:
			assert_true(tiles.has(_other(ctx, t)), "image of %s is a site" % t)
		for k in range(1, tiles.size()):
			var a := tiles[k - 1]
			var b := tiles[k]
			assert_true(a.y < b.y or (a.y == b.y and a.x < b.x), "row-major")


## `lanes.lateral` moves the waypoints with the exits: straight lanes (wiggle 0, no barriers) stay on their rows.
func test_custom_lateral_lanes_run_on_their_rows() -> void:
	for sym in [POINT, MIRROR]:
		for size_class in [MapSizeClass.SMALL, MapSizeClass.MEDIUM, MapSizeClass.LARGE]:
			var lanes := MapGenLanes.create(Vector2i(2, 2))
			lanes.lateral = Vector2i(100, 900)
			var ctx := _run(_preset(sym, lanes), size_class, 1, 3)
			var h := ctx.canvas.size.y
			var rows := [(h - 1) * 100 / 1000, h - 1 - (h - 1) * 100 / 1000]
			for i in 2:
				for cell: Vector2i in ctx.lanes[i]:
					assert_eq(cell.y, rows[i], "sym %d size %d lane %d at %s" % [sym, size_class, i, cell])


func test_zero_lanes_carve_nothing() -> void:
	var lanes := MapGenLanes.create(Vector2i(1, 1))
	lanes.count = Vector2i(0, 0)
	var ctx := _ctx(_preset(POINT, lanes, null, [], [_lane_slot()]), MapSizeClass.SMALL, 1, 4)
	FrameStep.new().run(ctx)
	BlueprintStep.new().run(ctx)
	var draws := ctx.random.draws
	LaneStep.new().run(ctx)
	assert_eq(ctx.lanes.size(), 0)
	assert_eq(ctx.choke_gaps.size(), 0)
	assert_eq(ctx.random.draws, draws)
	for cell in ctx.canvas.cells():
		assert_ne(ctx.canvas.role_at(cell), CellRole.LANE)


## A rolled lane count of 0 leaves the `on_lane` slots nothing to pick from: each slot's picks (count.y, no draw)
## are counted as skipped, and the centre fallback gives the map its one site, without drawing.
func test_zero_rolled_lanes_skip_the_lane_picks_and_place_the_centre() -> void:
	var lanes := MapGenLanes.create(Vector2i(0, 1))
	var slots := [MapGenObjectiveSlot.create(Vector2i(1, 2), Vector2i(0, 1000), Vector2i(0, 1000), true, &"lane"),
			MapGenObjectiveSlot.create(Vector2i(0, 3), Vector2i(0, 1000), Vector2i(0, 1000), true, &"lane")]
	var found := 0
	for seed_value in 20:
		var ctx := _ctx(_preset(POINT, lanes, null, [], slots), MapSizeClass.SMALL, 1, seed_value)
		FrameStep.new().run(ctx)
		if ctx.lane_count != 0:
			continue
		found += 1
		BlueprintStep.new().run(ctx)
		var draws := ctx.random.draws
		LaneStep.new().run(ctx)
		assert_eq(ctx.skipped_site_picks, 2 + 3, "seed %d: count.y of each lane slot" % seed_value)
		assert_eq(ctx.random.draws, draws, "no draws")
		assert_eq(ctx.sites.size(), 1)
		assert_eq(ctx.sites[0].cell, Vector2i(8, 6), "the centre")
		assert_true(ctx.centre_fallback_site)
	assert_gt(found, 0, "some seed rolls 0 lanes")
