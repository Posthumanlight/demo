extends GutTest
## FillStep, FeatureStep and CleanupStep (procedural-battle-maps.md §5.4, §5.6, §5.7).

const POINT := MapGenPreset.Symmetry.POINT
const MIRROR := MapGenPreset.Symmetry.MIRROR


func _preset(weights: Dictionary, rounds: int = 0, features: Array = []) -> MapGenPreset:
	var preset := MapGenPreset.new()
	preset.id = &"t"
	preset.size_classes = [MapSizeClass.SMALL]
	preset.deploy_depth = 2
	preset.lanes = MapGenLanes.create(Vector2i(3, 3), 0, 1)
	preset.chokes = MapGenChokes.create(0, Vector2i(1, 2), true)
	preset.barriers.append(MapGenAreaRule.create(Rect2i(300, 0, 100, 1000)))
	preset.barriers.append(MapGenAreaRule.create(Rect2i(600, 0, 100, 1000)))
	for k in weights:
		preset.fill_weights[k] = weights[k]
	preset.smoothing_rounds = rounds
	for f in features:
		preset.features.append(f)
	return preset


func _pipeline_ctx(preset: MapGenPreset, seed_value: int) -> MapGenContext:
	var request := MapGenRequest.new()
	request.preset = preset
	request.size_class = MapSizeClass.SMALL
	request.max_footprint = 1
	request.seed = seed_value
	var ctx := MapGenContext.new()
	ctx.request = request
	ctx.preset = preset
	ctx.random = MapGenRandom.new(seed_value, 0)
	FrameStep.new().run(ctx)
	BlueprintStep.new().run(ctx)
	LaneStep.new().run(ctx)
	return ctx


## An all-FREE field of w x h with deploy columns at both ends (point symmetric).
func _free_ctx(preset: MapGenPreset, w: int, h: int, symmetry: MapSymmetry = null) -> MapGenContext:
	var rows := PackedStringArray()
	for y in h:
		var row := "1" + ".".repeat(w - 2) + "2"
		rows.append(row)
	return MapGenFixtures.context_from_ascii(rows, preset, 1, symmetry)


func _symmetric(canvas: MapCanvas) -> bool:
	for cell in canvas.cells():
		for img in canvas.symmetry.images(cell, canvas.size):
			if canvas.terrain_at(img) != canvas.terrain_at(cell) or canvas.role_at(img) != canvas.role_at(cell):
				return false
	return true


func _blocking(terrain: int) -> bool:
	return terrain == TerrainRole.LOW_OBSTACLE or terrain == TerrainRole.HIGH_OBSTACLE \
			or terrain == TerrainRole.WATER


func _count_reps(ctx: MapGenContext, role: int, terrain: int = -1) -> int:
	var n := 0
	for cell in ctx.canvas.representatives():
		if ctx.canvas.role_at(cell) == role and (terrain == -1 or ctx.canvas.terrain_at(cell) == terrain):
			n += 1
	return n


func test_fill_high_share_is_exact_over_free_representatives() -> void:
	var ctx := _free_ctx(_preset({TerrainRole.HIGH_OBSTACLE: 10}), 21, 15)
	var free_reps := _count_reps(ctx, CellRole.FREE)
	FillStep.new().run(ctx)
	var high := _count_reps(ctx, CellRole.FREE, TerrainRole.HIGH_OBSTACLE)
	assert_eq(high, free_reps * 10 / 100)
	assert_eq(_count_reps(ctx, CellRole.FREE, TerrainRole.OPEN), free_reps - high)
	assert_eq(ctx.fill_values.size(), 21 * 15)


func test_fill_exact_shares_for_several_roles() -> void:
	var weights := {TerrainRole.HIGH_OBSTACLE: 10, TerrainRole.LOW_OBSTACLE: 7, TerrainRole.WATER: 5,
			TerrainRole.ROUGH: 20}
	var ctx := _free_ctx(_preset(weights), 21, 15)
	var free_reps := _count_reps(ctx, CellRole.FREE)
	FillStep.new().run(ctx)
	assert_eq(_count_reps(ctx, CellRole.FREE, TerrainRole.HIGH_OBSTACLE), free_reps * 10 / 100)
	assert_eq(_count_reps(ctx, CellRole.FREE, TerrainRole.LOW_OBSTACLE), free_reps * 7 / 100)
	assert_eq(_count_reps(ctx, CellRole.FREE, TerrainRole.WATER), free_reps * 5 / 100)
	assert_eq(_count_reps(ctx, CellRole.FREE, TerrainRole.ROUGH), free_reps * 20 / 100)
	assert_true(_symmetric(ctx.canvas))


func test_fill_makes_no_random_draws() -> void:
	var ctx := _pipeline_ctx(_preset({TerrainRole.HIGH_OBSTACLE: 20}, 2), 5)
	var before := ctx.random.draws
	FillStep.new().run(ctx)
	assert_eq(ctx.random.draws, before)


func test_protected_roles_never_block_and_barrier_is_high() -> void:
	var weights := {TerrainRole.HIGH_OBSTACLE: 40, TerrainRole.LOW_OBSTACLE: 30, TerrainRole.WATER: 20}
	for seed_value in [1, 2, 3]:
		var ctx := _pipeline_ctx(_preset(weights, 2), seed_value)
		FillStep.new().run(ctx)
		var barriers := 0
		for cell in ctx.canvas.cells():
			var terrain := ctx.canvas.terrain_at(cell)
			if ctx.canvas.is_protected(cell):
				assert_false(_blocking(terrain), "protected cell %s is blocking" % cell)
			elif ctx.canvas.role_at(cell) == CellRole.BARRIER:
				barriers += 1
				assert_eq(terrain, TerrainRole.HIGH_OBSTACLE)
		assert_gt(barriers, 0)


func test_lane_rough_only_when_allowed() -> void:
	var weights := {TerrainRole.ROUGH: 50}
	var allowed := _pipeline_ctx(_preset(weights), 4)
	allowed.preset.lanes.rough_allowed = true
	FillStep.new().run(allowed)
	var rough := 0
	for cell in allowed.canvas.cells():
		if allowed.canvas.role_at(cell) == CellRole.LANE and allowed.canvas.terrain_at(cell) == TerrainRole.ROUGH:
			rough += 1
	assert_gt(rough, 0)
	var denied := _pipeline_ctx(_preset(weights), 4)
	denied.preset.lanes.rough_allowed = false
	FillStep.new().run(denied)
	for cell in denied.canvas.cells():
		if denied.canvas.role_at(cell) == CellRole.LANE:
			assert_eq(denied.canvas.terrain_at(cell), TerrainRole.OPEN)


func test_smoothing_removes_an_isolated_obstacle() -> void:
	var ctx := _free_ctx(_preset({}, 1), 21, 15)
	ctx.canvas.write_terrain(Vector2i(10, 7), TerrainRole.HIGH_OBSTACLE)
	ctx.canvas.write_terrain(Vector2i(5, 3), TerrainRole.LOW_OBSTACLE)
	FillStep.new().smooth(ctx)
	assert_eq(ctx.canvas.terrain_at(Vector2i(10, 7)), TerrainRole.OPEN)
	assert_eq(ctx.canvas.terrain_at(Vector2i(5, 3)), TerrainRole.OPEN)
	assert_eq(ctx.canvas.terrain_at(Vector2i(15, 11)), TerrainRole.OPEN)
	assert_true(_symmetric(ctx.canvas))


func test_smoothing_fills_a_surrounded_hole() -> void:
	var ctx := _free_ctx(_preset({}, 1), 21, 15)
	for y in range(6, 9):
		for x in range(9, 12):
			if x != 10 or y != 7:
				ctx.canvas.write_terrain(Vector2i(x, y), TerrainRole.HIGH_OBSTACLE)
	FillStep.new().smooth(ctx)
	assert_eq(ctx.canvas.terrain_at(Vector2i(10, 7)), TerrainRole.HIGH_OBSTACLE)
	assert_true(_symmetric(ctx.canvas))


func test_stamp_lands_whole_and_symmetric() -> void:
	var stamp := MapGenStamp.create(&"s", PackedStringArray(["wWw", "W.W", "wWw"]))
	var feature := MapGenFeature.create(stamp, Vector2i(1, 1))
	var ctx := _free_ctx(_preset({}, 0, [feature]), 21, 15)
	FeatureStep.new().run(ctx)
	assert_true(_symmetric(ctx.canvas))
	var rows := ctx.canvas.to_ascii()
	var found := 0
	var whole := 0
	for y in range(0, 13):
		for x in range(0, 19):
			if rows[y].substr(x, 3) == "wWw" and rows[y + 1].substr(x, 3) == "W.W" \
					and rows[y + 2].substr(x, 3) == "wWw":
				found += 1
	for row in rows:
		whole += row.count("W")
	# The stamp and its image: 4 W each.
	assert_eq(whole, 8)
	assert_gte(found, 1)


func test_stamp_never_lands_on_protected_cells() -> void:
	var stamp := MapGenStamp.create(&"s", PackedStringArray(["WW", "WW"]))
	var feature := MapGenFeature.create(stamp, Vector2i(5, 5))
	var ctx := _pipeline_ctx(_preset({}, 0, [feature]), 9)
	FeatureStep.new().run(ctx)
	for cell in ctx.canvas.cells():
		if ctx.canvas.role_at(cell) != CellRole.FREE:
			assert_false(_blocking(ctx.canvas.terrain_at(cell)) and ctx.canvas.role_at(cell) != CellRole.BARRIER)
	assert_true(_symmetric(ctx.canvas))


func test_sealed_pocket_becomes_high_obstacle() -> void:
	var rows := PackedStringArray([
		"1.........2",
		"1.........2",
		"1...WWW...2",
		"1...W.W...2",
		"1...WWW...2",
		"1.........2",
		"1.........2",
	])
	var ctx := MapGenFixtures.context_from_ascii(rows, _preset({}), 1)
	CleanupStep.new().run(ctx)
	assert_eq(ctx.canvas.terrain_at(Vector2i(5, 3)), TerrainRole.HIGH_OBSTACLE)
	assert_eq(ctx.canvas.terrain_at(Vector2i(3, 3)), TerrainRole.OPEN)
	assert_true(_symmetric(ctx.canvas))


func test_pocket_cleanup_leaves_protected_cells() -> void:
	var rows := PackedStringArray([
		"1.........2",
		"1.........2",
		"1...WWW...2",
		"1...W*W...2",
		"1...WWW...2",
		"1.........2",
		"1.........2",
	])
	var ctx := MapGenFixtures.context_from_ascii(rows, _preset({}), 1)
	CleanupStep.new().run(ctx)
	assert_eq(ctx.canvas.terrain_at(Vector2i(5, 3)), TerrainRole.OPEN)
	assert_eq(ctx.canvas.role_at(Vector2i(5, 3)), CellRole.OBJECTIVE)


func test_dead_end_sliver_becomes_high_obstacle() -> void:
	var rows := PackedStringArray([
		"1.........2",
		"1.........2",
		"1.WWW.WWW.2",
		"1...W.W...2",
		"1.WWW.WWW.2",
		"1.........2",
		"1.........2",
	])
	var ctx := MapGenFixtures.context_from_ascii(rows, _preset({}), 1, MirrorSymmetry.new())
	CleanupStep.new().run(ctx)
	assert_eq(ctx.canvas.terrain_at(Vector2i(3, 3)), TerrainRole.HIGH_OBSTACLE)
	assert_eq(ctx.canvas.terrain_at(Vector2i(7, 3)), TerrainRole.HIGH_OBSTACLE)
	assert_eq(ctx.canvas.terrain_at(Vector2i(2, 3)), TerrainRole.OPEN)
	assert_true(_symmetric(ctx.canvas))


func test_lane_speck_is_opened() -> void:
	var ctx := _free_ctx(_preset({}), 11, 7)
	ctx.canvas.write_role(Vector2i(5, 3), CellRole.LANE)
	ctx.canvas.write_terrain(Vector2i(5, 3), TerrainRole.LOW_OBSTACLE)
	CleanupStep.new().run(ctx)
	assert_eq(ctx.canvas.terrain_at(Vector2i(5, 3)), TerrainRole.OPEN)


func test_canvas_stays_symmetric_after_every_step() -> void:
	var stamp := MapGenStamp.create(&"s", PackedStringArray(["wW", "Ww"]))
	var features := [MapGenFeature.create(stamp, Vector2i(2, 4))]
	var weights := {TerrainRole.HIGH_OBSTACLE: 15, TerrainRole.LOW_OBSTACLE: 10, TerrainRole.WATER: 5,
			TerrainRole.ROUGH: 10}
	for seed_value in [1, 2, 3, 4]:
		var ctx := _pipeline_ctx(_preset(weights, 2, features), seed_value)
		for step: MapGenStep in [FillStep.new(), FeatureStep.new(), CleanupStep.new()]:
			step.run(ctx)
			assert_true(_symmetric(ctx.canvas), "asymmetric after %s (seed %d)" % [step.get_class(), seed_value])


func _full_ascii(seed_value: int) -> PackedStringArray:
	var stamp := MapGenStamp.create(&"s", PackedStringArray(["wW", "Ww"]))
	var features := [MapGenFeature.create(stamp, Vector2i(2, 4))]
	var weights := {TerrainRole.HIGH_OBSTACLE: 15, TerrainRole.LOW_OBSTACLE: 10, TerrainRole.WATER: 5}
	var ctx := _pipeline_ctx(_preset(weights, 2, features), seed_value)
	FillStep.new().run(ctx)
	FeatureStep.new().run(ctx)
	CleanupStep.new().run(ctx)
	return ctx.canvas.to_ascii()


func test_determinism() -> void:
	assert_eq(_full_ascii(7), _full_ascii(7))
	assert_ne(_full_ascii(7), _full_ascii(8))
