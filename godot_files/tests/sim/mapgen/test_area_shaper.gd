extends GutTest
## AreaShaper and the MapGenAreaRule variation fields (procedural-battle-maps.md §5.2).

const SYMMETRIES := [MapGenPreset.Symmetry.POINT, MapGenPreset.Symmetry.MIRROR]


func _ctx(symmetry: int, seed_value: int = 1, size_class: int = MapSizeClass.LARGE) -> MapGenContext:
	var preset := MapGenPreset.new()
	preset.id = &"t"
	preset.symmetry = symmetry
	preset.deploy_depth = 2
	preset.lanes = MapGenLanes.create(Vector2i(3, 3))
	var request := MapGenRequest.new()
	request.preset = preset
	request.size_class = size_class
	request.max_footprint = 1
	var ctx := MapGenContext.new()
	ctx.request = request
	ctx.preset = preset
	ctx.random = MapGenRandom.new(seed_value, 0)
	FrameStep.new().run(ctx)
	return ctx


func _rule(rect: Rect2i, gx := Vector2i.ZERO, gy := Vector2i.ZERO, depth := 0, pct := 0) -> MapGenAreaRule:
	var rule := MapGenAreaRule.create(rect)
	rule.grow_x = gx
	rule.grow_y = gy
	rule.rough_depth = depth
	rule.rough_pct = pct
	return rule


## The cells of an orbit-written area, as a set of every image.
func _area(ctx: MapGenContext, rule: MapGenAreaRule) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for cell in AreaShaper.cells(ctx, rule, 0):
		for img in ctx.canvas.symmetry.images(cell, ctx.canvas.size):
			out[img] = true
	return out


func _is_symmetric(ctx: MapGenContext, area: Dictionary[Vector2i, bool]) -> bool:
	for cell in area:
		for img in ctx.canvas.symmetry.images(cell, ctx.canvas.size):
			if not area.has(img):
				return false
	return true


func _plain_rect(size: Vector2i, r: Rect2i) -> Rect2i:
	var x0 := size.x * r.position.x / 1000
	var y0 := size.y * r.position.y / 1000
	return Rect2i(x0, y0, size.x * (r.position.x + r.size.x) / 1000 - x0,
			size.y * (r.position.y + r.size.y) / 1000 - y0)


func test_defaults_reproduce_the_plain_rect_with_no_draws() -> void:
	for sym in SYMMETRIES:
		var ctx := _ctx(sym)
		var rect := Rect2i(300, 100, 200, 400)
		var before := ctx.random.draws
		var area := _area(ctx, _rule(rect))
		var plain := _plain_rect(ctx.canvas.size, rect)
		var expected: Dictionary[Vector2i, bool] = {}
		for y in range(plain.position.y, plain.end.y):
			for x in range(plain.position.x, plain.end.x):
				for img in ctx.canvas.symmetry.images(Vector2i(x, y), ctx.canvas.size):
					expected[img] = true
		var got := area.keys()
		var want := expected.keys()
		got.sort()
		want.sort()
		assert_eq(got, want, "plain rect, orbit-written (sym %d)" % sym)
		assert_eq(ctx.random.draws, before, "no draws")


func test_grow_moves_edges_within_bounds_and_draws_once_per_range() -> void:
	for seed_value in range(1, 8):
		var ctx := _ctx(MapGenPreset.Symmetry.MIRROR, seed_value)
		var rect := Rect2i(400, 300, 200, 400)
		var rule := _rule(rect, Vector2i(-100, 100), Vector2i(0, 100))
		var before := ctx.random.draws
		var cells := AreaShaper.cells(ctx, rule, 0)
		assert_eq(ctx.random.draws - before, 2)
		var size := ctx.canvas.size
		var plain := _plain_rect(size, rect)
		var lo := plain.grow_individual(-(size.x * 100 / 1000), -(size.y * 0), -(size.x * 100 / 1000), 0)
		var hi := plain.grow_individual(size.x * 100 / 1000, size.y * 100 / 1000, size.x * 100 / 1000, size.y * 100 / 1000)
		for cell in cells:
			for img in ctx.canvas.symmetry.images(cell, size):
				assert_true(hi.has_point(img), "%s inside the largest box" % img)
		var area := _area(ctx, rule)
		for y in range(lo.position.y, lo.end.y):
			for x in range(lo.position.x, lo.end.x):
				assert_true(area.has(Vector2i(x, y)), "%s inside the smallest box" % Vector2i(x, y))
	var ctx2 := _ctx(MapGenPreset.Symmetry.POINT)
	var base := ctx2.random.draws
	AreaShaper.cells(ctx2, _rule(Rect2i(400, 300, 200, 400), Vector2i(50, 50), Vector2i(0, 0)), 0)
	assert_eq(ctx2.random.draws - base, 0, "single-value ranges draw nothing")
	AreaShaper.cells(ctx2, _rule(Rect2i(400, 300, 200, 400), Vector2i(50, 50), Vector2i(0, 90)), 0)
	assert_eq(ctx2.random.draws - base, 1, "only the real range draws")


func test_a_single_grow_value_moves_both_edges() -> void:
	var ctx := _ctx(MapGenPreset.Symmetry.MIRROR)
	var size := ctx.canvas.size
	var rect := Rect2i(400, 300, 200, 400)
	var plain := _plain_rect(size, rect)
	var dx := size.x * 80 / 1000
	var area := _area(ctx, _rule(rect, Vector2i(80, 80)))
	var y := plain.position.y + 1
	assert_true(area.has(Vector2i(plain.position.x - dx, y)))
	assert_false(area.has(Vector2i(plain.position.x - dx - 1, y)))


func test_rough_outline_differs_between_seeds_and_stays_symmetric() -> void:
	for sym in SYMMETRIES:
		var shapes: Array = []
		for seed_value in range(1, 4):
			var ctx := _ctx(sym, seed_value)
			var area := _area(ctx, _rule(Rect2i(350, 250, 300, 500), Vector2i.ZERO, Vector2i.ZERO, 2, 50))
			assert_true(_is_symmetric(ctx, area), "symmetric (sym %d, seed %d)" % [sym, seed_value])
			shapes.append(area.keys())
		assert_true(shapes[0] != shapes[1] or shapes[1] != shapes[2], "outline varies with the seed (sym %d)" % sym)


func test_the_canvas_stays_symmetric_through_the_blueprint() -> void:
	for sym in SYMMETRIES:
		var ctx := _ctx(sym, 3)
		ctx.preset.keep_open = [_rule(Rect2i(100, 300, 200, 400), Vector2i(-50, 50), Vector2i(0, 0), 1, 40)]
		ctx.preset.barriers = [_rule(Rect2i(350, 250, 300, 500), Vector2i(-50, 50), Vector2i(-50, 0), 2, 50)]
		BlueprintStep.new().run(ctx)
		var size := ctx.canvas.size
		for cell in ctx.canvas.cells():
			for img in ctx.canvas.symmetry.images(cell, size):
				assert_eq(ctx.canvas.role_at(img), ctx.canvas.role_at(cell))
		var blocked := 0
		for cell in ctx.canvas.cells():
			if ctx.canvas.role_at(cell) == CellRole.BARRIER:
				blocked += 1
		assert_gt(blocked, 0)


func test_roughening_keeps_the_core_of_an_interior_block() -> void:
	var depth := 2
	for sym in SYMMETRIES:
		for seed_value in range(1, 6):
			var ctx := _ctx(sym, seed_value)
			var rect := Rect2i(400, 300, 200, 406) # snaps to a rect that is its own image on LARGE
			var base := _plain_rect(ctx.canvas.size, rect)
			var area := _area(ctx, _rule(rect, Vector2i.ZERO, Vector2i.ZERO, depth, 100))
			for y in range(base.position.y + depth, base.end.y - depth):
				for x in range(base.position.x + depth, base.end.x - depth):
					assert_true(area.has(Vector2i(x, y)), "core cell %s" % Vector2i(x, y))
			for y in range(base.position.y + depth, base.end.y - depth):
				assert_gte(_longest_run(area, Vector2i(base.position.x, y), Vector2i.RIGHT, base.size.x + 2 * depth),
						base.size.x - 2 * depth, "row %d" % y)


## Ruling (Task 3 review): a rect that is not its own image (the flanks block on SMALL: [4,12) x [4,8), image
## [5,13) x [5,9)) is roughened against the written area (rect joined with its image), so only cells within
## `rough_depth` of that area's outline flip: the inset core of the rect and of its image never flips, and no
## cell deeper than `rough_depth` (inside or outside) changes.
func test_roughening_measures_depth_against_the_written_area() -> void:
	var depth := 1
	var rect := Rect2i(250, 310, 500, 380)
	var flipped := 0
	for pct in [35, 100]:
		for seed_value in range(1, 21):
			var ctx := _ctx(MapGenPreset.Symmetry.POINT, seed_value, MapSizeClass.SMALL)
			var size := ctx.canvas.size
			var r := _plain_rect(size, rect)
			assert_eq(r, Rect2i(4, 4, 8, 4), "the flanks SMALL rect")
			var base: Dictionary[Vector2i, bool] = {}
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					for img in ctx.canvas.symmetry.images(Vector2i(x, y), size):
						base[img] = true
			var area := _area(ctx, _rule(rect, Vector2i.ZERO, Vector2i.ZERO, depth, pct))
			var label := "pct %d seed %d" % [pct, seed_value]
			var core := r.grow(-depth)
			for y in range(core.position.y, core.end.y):
				for x in range(core.position.x, core.end.x):
					for img in ctx.canvas.symmetry.images(Vector2i(x, y), size):
						assert_true(area.has(img), "%s: core cell %s stays" % [label, img])
			for cell in ctx.canvas.cells():
				if area.has(cell) != base.has(cell):
					flipped += 1
					assert_lte(_outline_distance(base, size, cell), depth, "%s: %s flipped deeper than %d"
							% [label, cell, depth])
	assert_gt(flipped, 0, "roughening really flipped cells")


## Chebyshev distance from `cell` to the nearest in-map cell on the other side of the area's outline (off-map
## cells ignored).
func _outline_distance(area: Dictionary[Vector2i, bool], size: Vector2i, cell: Vector2i) -> int:
	var best := 1 << 20
	for y in size.y:
		for x in size.x:
			var other := Vector2i(x, y)
			if area.has(other) != area.has(cell):
				best = mini(best, maxi(absi(other.x - cell.x), absi(other.y - cell.y)))
	return best


func test_roughened_border_walls_stay_closed() -> void:
	var flipped := 0
	# A full-height band must keep every row and block every left-to-right path; a full-width band the same
	# top to bottom, even at rough_pct 50 (a half-way flip is what opens a border corridor).
	for sym in SYMMETRIES:
		for seed_value in range(1, 13):
			var ctx := _ctx(sym, seed_value)
			var size := ctx.canvas.size
			var tall := _area(ctx, _rule(Rect2i(300, 0, 400, 1000), Vector2i.ZERO, Vector2i.ZERO, 2, 50))
			for y in size.y:
				var any := false
				for x in size.x:
					any = any or tall.has(Vector2i(x, y))
				assert_true(any, "row %d keeps an area cell (sym %d seed %d)" % [y, sym, seed_value])
			assert_false(_crosses(tall, size, true), "no path across the full-height band (sym %d seed %d)" % [sym, seed_value])
			flipped += _differs_from_plain(tall, size, Rect2i(300, 0, 400, 1000))
			var wide := _area(ctx, _rule(Rect2i(0, 300, 1000, 400), Vector2i.ZERO, Vector2i.ZERO, 2, 50))
			for x in size.x:
				var any := false
				for y in size.y:
					any = any or wide.has(Vector2i(x, y))
				assert_true(any, "column %d keeps an area cell (sym %d seed %d)" % [x, sym, seed_value])
			assert_false(_crosses(wide, size, false), "no path across the full-width band (sym %d seed %d)" % [sym, seed_value])
			flipped += _differs_from_plain(wide, size, Rect2i(0, 300, 1000, 400))
	assert_gt(flipped, 0, "roughening really flipped cells (the bands are thick enough for depth 2)")


## Number of cells whose membership differs from the plain permille rect.
func _differs_from_plain(area: Dictionary[Vector2i, bool], size: Vector2i, rect: Rect2i) -> int:
	var plain := _plain_rect(size, rect)
	var n := 0
	for y in size.y:
		for x in size.x:
			var cell := Vector2i(x, y)
			if area.has(cell) != plain.has_point(cell):
				n += 1
	return n


## 8-connected BFS over cells outside the area: from the left column to the right column (`horizontal`), or from
## the top row to the bottom row.
func _crosses(area: Dictionary[Vector2i, bool], size: Vector2i, horizontal: bool) -> bool:
	var seen: Dictionary[Vector2i, bool] = {}
	var queue: Array[Vector2i] = []
	for i in (size.y if horizontal else size.x):
		var start := Vector2i(0, i) if horizontal else Vector2i(i, 0)
		if not area.has(start):
			seen[start] = true
			queue.append(start)
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if (horizontal and c.x == size.x - 1) or (not horizontal and c.y == size.y - 1):
			return true
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var n := c + Vector2i(dx, dy)
				if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y or area.has(n) or seen.has(n):
					continue
				seen[n] = true
				queue.append(n)
	return false


func _longest_run(area: Dictionary[Vector2i, bool], start: Vector2i, step: Vector2i, length: int) -> int:
	var best := 0
	var run := 0
	for i in length:
		if area.has(start + step * i):
			run += 1
			best = maxi(best, run)
		else:
			run = 0
	return best


func test_same_seed_same_cells() -> void:
	var rule := _rule(Rect2i(350, 250, 300, 500), Vector2i(-50, 50), Vector2i(-50, 0), 2, 40)
	var a := AreaShaper.cells(_ctx(MapGenPreset.Symmetry.POINT, 4), rule, 1)
	var b := AreaShaper.cells(_ctx(MapGenPreset.Symmetry.POINT, 4), rule, 1)
	assert_eq(a, b)
	assert_ne(a, AreaShaper.cells(_ctx(MapGenPreset.Symmetry.POINT, 5), rule, 1))


func test_validate_rejects_bad_variation() -> void:
	assert_eq(_rule(Rect2i(300, 300, 400, 400)).validate().size(), 0)
	assert_eq(_rule(Rect2i(200, 200, 600, 600), Vector2i(-100, 50), Vector2i(0, 100), 2, 35).validate().size(), 0)
	assert_gt(_rule(Rect2i(300, 300, 400, 400), Vector2i(50, -50)).validate().size(), 0, "unordered")
	assert_gt(_rule(Rect2i(300, 300, 400, 400), Vector2i(-1001, 0)).validate().size(), 0, "below -1000")
	assert_gt(_rule(Rect2i(300, 300, 400, 400), Vector2i.ZERO, Vector2i(0, 1001)).validate().size(), 0, "above 1000")
	assert_gt(_rule(Rect2i(300, 300, 400, 400), Vector2i.ZERO, Vector2i.ZERO, 1, 101).validate().size(), 0, "pct")
	assert_gt(_rule(Rect2i(300, 300, 400, 400), Vector2i.ZERO, Vector2i.ZERO, 1, -1).validate().size(), 0, "pct")
	assert_gt(_rule(Rect2i(300, 300, 400, 400), Vector2i.ZERO, Vector2i.ZERO, -1, 10).validate().size(), 0, "depth")
	assert_gt(_rule(Rect2i(300, 300, 100, 100), Vector2i.ZERO, Vector2i.ZERO, 2, 10).validate().size(), 0, "too deep")
	assert_gt(_rule(Rect2i(200, 200, 600, 600), Vector2i(-300, -300), Vector2i.ZERO, 2, 10).validate().size(), 0,
			"shrunk too deep")
	var preset := MapGenPreset.new()
	preset.id = &"t"
	preset.size_classes = [MapSizeClass.SMALL]
	preset.barriers = [_rule(Rect2i(300, 300, 400, 400), Vector2i.ZERO, Vector2i.ZERO, 1, 101)]
	assert_gt(preset.validate().size(), 0, "preset validation delegates")
