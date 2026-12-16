extends GutTest
## FrameStep and BlueprintStep (procedural-battle-maps.md §5.1, §5.2).


func _ctx(size_class: int, symmetry: int, max_footprint: int = 1, seed_value: int = 5,
		lanes: Vector2i = Vector2i(3, 3)) -> MapGenContext:
	var preset := MapGenPreset.new()
	preset.id = &"t"
	preset.symmetry = symmetry
	preset.deploy_depth = 2
	preset.lanes = MapGenLanes.create(lanes)
	preset.keep_open = [MapGenAreaRule.create(Rect2i(300, 100, 100, 200))]
	preset.barriers = [MapGenAreaRule.create(Rect2i(700, 600, 100, 300)),
			MapGenAreaRule.create(Rect2i(0, 400, 200, 200))]
	preset.objectives = [
			MapGenObjectiveSlot.create(Vector2i(1, 1), Vector2i(1000, 1000), Vector2i(500, 500), false, &"centre"),
			MapGenObjectiveSlot.create(Vector2i(1, 1), Vector2i(1000, 1000), Vector2i(0, 0), false, &"flank"),
			MapGenObjectiveSlot.create(Vector2i(1, 1), Vector2i(500, 500), Vector2i(0, 1000), true, &"lane")]
	var request := MapGenRequest.new()
	request.preset = preset
	request.size_class = size_class
	request.max_footprint = max_footprint
	var ctx := MapGenContext.new()
	ctx.request = request
	ctx.preset = preset
	ctx.random = MapGenRandom.new(seed_value, 0)
	return ctx


func _run(ctx: MapGenContext) -> void:
	FrameStep.new().run(ctx)
	BlueprintStep.new().run(ctx)


func _images(ctx: MapGenContext, cell: Vector2i) -> Array[Vector2i]:
	return ctx.symmetry.images(cell, ctx.canvas.size)


func _other(ctx: MapGenContext, cell: Vector2i) -> Vector2i:
	for img in _images(ctx, cell):
		if img != cell:
			return img
	return cell


func test_zones_are_images_and_exits_on_inner_column() -> void:
	for size_class in [MapSizeClass.SMALL, MapSizeClass.MEDIUM, MapSizeClass.LARGE]:
		for sym in [MapGenPreset.Symmetry.POINT, MapGenPreset.Symmetry.MIRROR]:
			var ctx := _ctx(size_class, sym, 3)
			_run(ctx)
			var size := MapSizeClass.size_of(size_class)
			assert_eq(ctx.canvas.size, size)
			assert_eq(ctx.zones.size(), 2)
			assert_eq(ctx.zones[0].size(), 3 * size.y, "3 columns, full height")
			assert_eq(ctx.zones[1].size(), ctx.zones[0].size())
			for cell: Vector2i in ctx.zones[0]:
				assert_lt(cell.x, 3)
				assert_eq(ctx.canvas.role_at(cell), CellRole.DEPLOY)
				assert_true(ctx.zones[1].has(_other(ctx, cell)), "image of %s in zone 1" % cell)
			assert_eq(ctx.lane_count, 3)
			assert_eq(ctx.exits[0].size(), 3)
			assert_eq(ctx.exits[1].size(), 3)
			for i in 3:
				var e: Vector2i = ctx.exits[0][i]
				assert_eq(e.x, 2, "inner column")
				assert_eq(e.y, (i * 2 + 1) * size.y / 6)
				assert_true(ctx.zones[0].has(e))
				assert_eq(ctx.exits[1][i], _other(ctx, e))


func test_default_lateral_keeps_the_quarter_rows() -> void:
	for size_class in [MapSizeClass.SMALL, MapSizeClass.MEDIUM, MapSizeClass.LARGE]:
		for n in [1, 2, 3, 4]:
			var ctx := _ctx(size_class, MapGenPreset.Symmetry.POINT, 1, 5, Vector2i(n, n))
			_run(ctx)
			var h := ctx.canvas.size.y
			for i in n:
				assert_eq((ctx.exits[0][i] as Vector2i).y, (2 * i + 1) * h / (2 * n), "size %d lanes %d lane %d"
						% [size_class, n, i])


func test_custom_lateral_puts_exits_on_its_rows() -> void:
	# lateral (100, 900): lane 0 on row (H-1)*100/1000, lane n-1 on its image, the rest evenly between (the lower
	# half derived from the upper half, so the rows stay images of each other).
	var expected := {
		MapSizeClass.SMALL: {2: [1, 11], 3: [1, 6, 11], 4: [1, 4, 8, 11]},
		MapSizeClass.MEDIUM: {2: [1, 13], 3: [1, 7, 13], 4: [1, 5, 9, 13]},
		MapSizeClass.LARGE: {2: [1, 15], 3: [1, 8, 15], 4: [1, 5, 11, 15]},
	}
	for size_class: int in expected:
		for n: int in expected[size_class]:
			for sym in [MapGenPreset.Symmetry.POINT, MapGenPreset.Symmetry.MIRROR]:
				var ctx := _ctx(size_class, sym, 1, 5, Vector2i(n, n))
				ctx.preset.lanes.lateral = Vector2i(100, 900)
				_run(ctx)
				var rows: Array = []
				for e: Vector2i in ctx.exits[0]:
					rows.append(e.y)
				var label := "size %d lanes %d sym %d" % [size_class, n, sym]
				assert_eq(rows, expected[size_class][n], label)
				for i in n:
					assert_eq(ctx.exits[1][i], _other(ctx, ctx.exits[0][i]), label)
					assert_eq(rows[i] + rows[n - 1 - i], ctx.canvas.size.y - 1, "%s: rows are images" % label)


func test_custom_lateral_with_one_lane_is_the_centre_row() -> void:
	var ctx := _ctx(MapSizeClass.SMALL, MapGenPreset.Symmetry.POINT, 1, 5, Vector2i(1, 1))
	ctx.preset.lanes.lateral = Vector2i(150, 850)
	_run(ctx)
	assert_eq((ctx.exits[0][0] as Vector2i).y, 6)


func test_depth_is_at_least_preset_depth() -> void:
	var ctx := _ctx(MapSizeClass.SMALL, MapGenPreset.Symmetry.POINT, 1)
	_run(ctx)
	assert_eq(ctx.zones[0].size(), 2 * 13)


func test_depth_grows_to_hold_150_percent_of_the_largest_army() -> void:
	var ctx := _ctx(MapSizeClass.LARGE, MapGenPreset.Symmetry.POINT, 3)
	ctx.request.deploy_area.assign([9, 72])
	_run(ctx)
	# ceil(150 * 72 / (100 * 17)) = ceil(6.35) = 7 columns of 17 rows.
	assert_eq(ctx.zones[0].size(), 7 * 17)
	assert_eq(ctx.zones[1].size(), 7 * 17)
	assert_gte(ctx.zones[0].size() * 100, 150 * 72)
	for i in ctx.exits[0].size():
		assert_eq((ctx.exits[0][i] as Vector2i).x, 6, "exits on the deeper zone's inner column")


func test_capacity_depth_is_clamped_short_of_the_centre() -> void:
	var ctx := _ctx(MapSizeClass.SMALL, MapGenPreset.Symmetry.MIRROR, 1)
	ctx.request.deploy_area.assign([1000, 1000])
	_run(ctx)
	# (17 - 1) / 2 - 1 = 7: the zones never meet; capacity then fails and the builder reports the army.
	assert_eq(ctx.zones[0].size(), 7 * 13)
	for cell: Vector2i in ctx.zones[0]:
		assert_lt(cell.x, 7)


func test_centre_site_on_small_map() -> void:
	var ctx := _ctx(MapSizeClass.SMALL, MapGenPreset.Symmetry.POINT)
	_run(ctx)
	var centre: GeneratedSite = null
	for s in ctx.sites:
		if s.role == &"centre":
			centre = s
	assert_not_null(centre)
	assert_eq(centre.cell, Vector2i(8, 6))
	assert_eq(_images(ctx, centre.cell).size(), 1)


func test_flank_pair_on_small_map() -> void:
	# The fixture's flank slot is the top edge on the centre column (clear of the centre site's spacing).
	var point := _ctx(MapSizeClass.SMALL, MapGenPreset.Symmetry.POINT)
	_run(point)
	var cells: Array[Vector2i] = []
	for s in point.sites:
		if s.role == &"flank":
			cells.append(s.cell)
	assert_eq(cells, [Vector2i(8, 0), Vector2i(8, 12)])
	assert_true(_images(point, Vector2i(8, 0)).has(Vector2i(8, 12)))
	var mirror := _ctx(MapSizeClass.SMALL, MapGenPreset.Symmetry.MIRROR)
	_run(mirror)
	cells.clear()
	for s in mirror.sites:
		if s.role == &"flank":
			cells.append(s.cell)
	assert_eq(cells, [Vector2i(8, 0)], "the centre column is the MIRROR axis: its own image, counted once")


func test_sites_sorted_row_major_and_reserved_square() -> void:
	for mf: int in [1, 2, 3]:
		var ctx := _ctx(MapSizeClass.SMALL, MapGenPreset.Symmetry.POINT, mf)
		_run(ctx)
		assert_eq(ctx.sites.size(), 3)
		for i in range(1, ctx.sites.size()):
			var a := ctx.sites[i - 1].cell
			var b := ctx.sites[i].cell
			assert_true(a.y < b.y or (a.y == b.y and a.x < b.x))
		for s in ctx.sites:
			assert_true(s.reserved.has(s.cell))
			var reach := mf + 2
			for dy in range(-reach / 2, -reach / 2 + reach):
				for dx in range(-reach / 2, -reach / 2 + reach):
					var c := s.cell + Vector2i(dx, dy)
					if ctx.canvas.in_bounds(c):
						assert_true(s.reserved.has(c), "%s reserved" % c)
			for c in s.reserved:
				assert_eq(ctx.canvas.role_at(c), CellRole.OBJECTIVE)


func test_barriers_and_keep_open_symmetric_and_never_over_deploy() -> void:
	for sym in [MapGenPreset.Symmetry.POINT, MapGenPreset.Symmetry.MIRROR]:
		var ctx := _ctx(MapSizeClass.MEDIUM, sym, 3)
		_run(ctx)
		var seen_barrier := false
		var seen_open := false
		for cell in ctx.canvas.cells():
			var role := ctx.canvas.role_at(cell)
			if role == CellRole.BARRIER:
				seen_barrier = true
			if role == CellRole.KEEP_OPEN:
				seen_open = true
			for img in _images(ctx, cell):
				assert_eq(ctx.canvas.role_at(img), role, "orbit of %s" % cell)
		assert_true(seen_barrier)
		assert_true(seen_open)
		for slot in 2:
			for cell: Vector2i in ctx.zones[slot]:
				assert_eq(ctx.canvas.role_at(cell), CellRole.DEPLOY)


func test_rect_snapping() -> void:
	var ctx := _ctx(MapSizeClass.SMALL, MapGenPreset.Symmetry.POINT)
	ctx.preset.barriers = [MapGenAreaRule.create(Rect2i(450, 600, 100, 300))]
	ctx.preset.keep_open = []
	ctx.preset.objectives = []
	_run(ctx)
	# x: 17*450/1000=7 .. 17*550/1000=9 (excl) -> 7,8; y: 13*600/1000=7 .. 13*900/1000=11 -> 7..10
	assert_eq(ctx.canvas.role_at(Vector2i(7, 7)), CellRole.BARRIER)
	assert_eq(ctx.canvas.role_at(Vector2i(8, 10)), CellRole.BARRIER)
	assert_eq(ctx.canvas.role_at(Vector2i(6, 7)), CellRole.FREE)
	assert_eq(ctx.canvas.role_at(Vector2i(8, 7)), CellRole.BARRIER)
	assert_eq(ctx.canvas.role_at(Vector2i(8, 11)), CellRole.FREE)


func test_determinism() -> void:
	var a := _ctx(MapSizeClass.LARGE, MapGenPreset.Symmetry.POINT, 1, 77, Vector2i(1, 3))
	var b := _ctx(MapSizeClass.LARGE, MapGenPreset.Symmetry.POINT, 1, 77, Vector2i(1, 3))
	_run(a)
	_run(b)
	assert_eq(a.lane_count, b.lane_count)
	assert_eq(a.exits, b.exits)
	assert_eq(a.canvas._roles, b.canvas._roles)


func test_zero_lanes_no_exits() -> void:
	var ctx := _ctx(MapSizeClass.SMALL, MapGenPreset.Symmetry.POINT)
	ctx.preset.lanes = null
	ctx.preset.lanes = MapGenLanes.create(Vector2i(1, 1))
	ctx.preset.lanes.count = Vector2i(0, 0)
	_run(ctx)
	assert_eq(ctx.lane_count, 0)
	assert_eq(ctx.exits[0].size(), 0)
