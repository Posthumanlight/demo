extends GutTest
## The repairs and MapGenerator, the orchestrator (docs/design/procedural-battle-maps.md §7): steps, measure,
## the first failing check's repair per round, reroll, the skeleton fallback.

const OPEN_ROWS := [
	"11.........22",
	"11.........22",
	"11.........22",
	"11.........22",
	"11.........22",
	"11.........22",
	"11.........22",
]

const GAP_ROWS := [
	"11....W....22",
	"11....W....22",
	"11....W....22",
	"11.........22",
	"11....W....22",
	"11....W....22",
	"11....W....22",
]

const FULL_WALL_ROWS := [
	"11....W....22",
	"11....W....22",
	"11....W....22",
	"11....W....22",
	"11....W....22",
	"11....W....22",
	"11....W....22",
]

## The centre site is walled in.
const SEALED_SITE_ROWS := [
	"11.........22",
	"11.........22",
	"11...WWW...22",
	"11...W*W...22",
	"11...WWW...22",
	"11.........22",
	"11.........22",
]

## The only way across the wall band is a diagonal chain (5,2) -> (6,3) -> (7,4) whose corners are walls.
const DIAGONAL_ROWS := [
	"11...WWW...22",
	"11...WWW...22",
	"11....WW...22",
	"11...W.W...22",
	"11...WW....22",
	"11...WWW...22",
	"11...WWW...22",
]


## Wraps a repair and records each application: the metrics object it saw, whether it changed the map, and the
## fill weights after it.
class SpyRepair extends MapRepair:
	var inner: MapRepair
	var calls: Array = []

	func _init(p_inner: MapRepair) -> void:
		inner = p_inner

	func apply(ctx: MapGenContext, issue: MapIssue) -> bool:
		var changed := inner.apply(ctx, issue)
		calls.append({"metrics": ctx.metrics, "changed": changed, "weights": ctx.fill_weights.duplicate()})
		return changed


var _rules: RulesData = BattleBuilder.new().rules()
var _pathfinder := Pathfinder.new(MovementRulesFactory.new())
var _measurer := MapMeasurer.new(_rules, _pathfinder)


# --- helpers ------------------------------------------------------------------------------------

func _base_preset() -> MapGenPreset:
	var preset := MapGenPreset.new()
	preset.id = &"test"
	preset.size_classes = [MapSizeClass.SMALL, MapSizeClass.MEDIUM]
	preset.deploy_depth = 2
	return preset


## A middle barrier band and nothing else: sealed when no lane crosses it.
func _sealed_preset() -> MapGenPreset:
	var preset := _base_preset()
	preset.lanes = MapGenLanes.create(Vector2i(1, 1))
	preset.barriers.append(MapGenAreaRule.create(Rect2i(450, 0, 100, 1000)))
	return preset


## Chokepoints-like: two barrier bands crossed by three lanes, fill, a centre and a flank pair of sites.
func _rich_preset() -> MapGenPreset:
	var preset := _base_preset()
	preset.lanes = MapGenLanes.create(Vector2i(3, 3), 0, 1)
	preset.chokes = MapGenChokes.create(0, Vector2i(1, 2), true)
	preset.barriers.append(MapGenAreaRule.create(Rect2i(300, 0, 100, 1000)))
	preset.barriers.append(MapGenAreaRule.create(Rect2i(600, 0, 100, 1000)))
	preset.fill_weights[TerrainRole.HIGH_OBSTACLE] = 8
	preset.fill_weights[TerrainRole.ROUGH] = 10
	var centre := MapGenObjectiveSlot.create(Vector2i(1, 1), Vector2i(1000, 1000), Vector2i(500, 500), false,
			&"centre")
	var flank := MapGenObjectiveSlot.create(Vector2i(1, 1), Vector2i(1000, 1000), Vector2i(0, 250), false,
			&"flank")
	preset.objectives.append(centre)
	preset.objectives.append(flank)
	return preset


func test_metrics_carry_the_skipped_site_picks() -> void:
	var preset := _rich_preset()
	# depth 0 / lateral 0 always touches the deploy zone: both picks are skipped.
	preset.objectives.append(MapGenObjectiveSlot.create(Vector2i(2, 2), Vector2i(0, 0), Vector2i(0, 0)))
	var result := _generator().generate(_request(preset, 1, 3))
	assert_eq(result.metrics.skipped_site_picks, 2)
	assert_eq(result.metrics.to_dict()["skipped_site_picks"], 2)


func _request(preset: MapGenPreset, max_footprint: int, seed_value: int,
		size_class: int = MapSizeClass.SMALL) -> MapGenRequest:
	var r := MapGenRequest.new()
	r.preset = preset
	r.biome = MapGenFixtures.biome()
	r.alliances = [PackedInt32Array([1]), PackedInt32Array([2])]
	r.max_footprint = max_footprint
	r.deploy_area = [max_footprint * max_footprint, max_footprint * max_footprint]
	r.size_class = size_class
	r.seed = seed_value
	return r


func _generator() -> MapGenerator:
	return MapGenerator.new(_rules, _pathfinder)


func _ctx(rows: Array, preset: MapGenPreset, max_footprint: int = 1) -> MapGenContext:
	return MapGenFixtures.context_from_ascii(PackedStringArray(rows), preset, max_footprint)


func _point_symmetric(map: BattleMapDef) -> bool:
	for y in map.height:
		for x in map.width:
			var i := y * map.width + x
			var j := (map.height - 1 - y) * map.width + (map.width - 1 - x)
			if map.terrain_types[map.terrain[i]] != map.terrain_types[map.terrain[j]]:
				return false
	return true


func _symmetric(canvas: MapCanvas) -> bool:
	for cell in canvas.cells():
		for img in canvas.symmetry.images(cell, canvas.size):
			if canvas.terrain_at(img) != canvas.terrain_at(cell) or canvas.role_at(img) != canvas.role_at(cell):
				return false
	return true


func _scenario(result: GeneratedBattleMap, unit: UnitDef) -> BattleScenarioDef:
	var west: Array = result.deploy_zones[0]["cells"]
	var east: Array = result.deploy_zones[1]["cells"]
	var placements: Array[UnitPlacement] = [
		UnitPlacement.create(unit, 1, west[0]),
		UnitPlacement.create(unit, 2, east[0]),
	]
	var alliances: Array[PackedInt32Array] = [PackedInt32Array([1]), PackedInt32Array([2])]
	return BattleScenarioDef.create(result.map, placements, alliances)


# --- the generator ------------------------------------------------------------------------------

func test_sealed_wall_is_carved_not_rerolled() -> void:
	var generator := _generator()
	var steps: Array[MapGenStep] = [FrameStep.new(), BlueprintStep.new(), FillStep.new(), CleanupStep.new()]
	generator.set_steps(steps)
	var request := _request(_sealed_preset(), 1, 7)
	var before := generator.build_attempt(request, 0)
	assert_false(_measurer.measure(before).connected[1], "the blueprint is sealed before repairs")
	var result := generator.generate(request)
	assert_false(result.used_fallback)
	assert_eq(result.metrics.attempts, 1)
	assert_eq(result.attempt, 0)
	assert_true(result.metrics.repairs.has("connectivity→carve"), str(result.metrics.repairs))
	assert_true(result.metrics.connected[1])
	assert_true(_point_symmetric(result.map), "repairs are orbit writes")


func test_one_wide_gap_with_max_footprint_3_is_widened() -> void:
	var preset := _sealed_preset()
	preset.chokes = MapGenChokes.create(0, Vector2i(1, 1))
	preset.lanes.narrow_lanes_ok = true
	var generator := _generator()
	var request := _request(preset, 3, 11)
	var before := _measurer.measure(generator.build_attempt(request, 0))
	assert_true(before.connected[1], "the 1-wide crossing lets 1x1 through")
	assert_false(before.connected[3], "but not 3x3")
	var result := generator.generate(request)
	assert_false(result.used_fallback)
	assert_true(result.metrics.connected[3], "the gap was opened to 3 wide")
	assert_true(result.metrics.repairs.has("connectivity→carve"), str(result.metrics.repairs))


func test_impossible_min_routes_returns_the_fallback() -> void:
	# A wide barrier band crossed by one lane, so every added lane must cut through walls (on a bare open field
	# add_lane changes nothing, returns false and the attempt rerolls at once, unlogged).
	var preset := _sealed_preset()
	preset.barriers.clear()
	preset.barriers.append(MapGenAreaRule.create(Rect2i(300, 0, 400, 1000)))
	preset.constraints = MapGenConstraints.new()
	preset.constraints.min_routes = 6
	preset.max_attempts = 2
	preset.max_repair_rounds = 2
	var result := _generator().generate(_request(preset, 1, 3))
	assert_true(result.used_fallback)
	assert_true(result.metrics.used_fallback)
	assert_eq(result.metrics.attempts, 2)
	assert_true(result.metrics.repairs.has("routes→add_lane"), str(result.metrics.repairs))
	assert_true(result.metrics.connected[1], "the fallback skeleton is connected")
	assert_true(result.map.validate().is_empty())


func test_same_request_twice_is_identical() -> void:
	var a := _generator().generate(_request(_rich_preset(), 2, 42))
	var b := _generator().generate(_request(_rich_preset(), 2, 42))
	assert_eq(a.to_dict(), b.to_dict())
	assert_eq(a.generator_version, MapGenerator.GENERATOR_VERSION)
	assert_eq(a.preset_id, &"test")
	assert_eq(a.seed, 42)


func test_attempt_0_and_attempt_1_differ() -> void:
	var generator := _generator()
	var request := _request(_rich_preset(), 1, 5)
	var a := generator.build_attempt(request, 0)
	var b := generator.build_attempt(request, 1)
	assert_ne(a.canvas.to_ascii(), b.canvas.to_ascii())


func test_result_builds_a_battle_state_through_battle_services() -> void:
	var services := BattleServices.create_default(_rules)
	assert_not_null(services.mapgen)
	var result := services.mapgen.generate(_request(_rich_preset(), 1, 9))
	assert_eq(result.deploy_zones.size(), 2)
	assert_eq(result.deploy_zones[0]["sides"], PackedInt32Array([1]))
	assert_eq(result.deploy_zones[1]["sides"], PackedInt32Array([2]))
	assert_eq(result.sites.size(), 3, "centre plus a flank pair")
	var trooper: UnitDef = load("res://data/units/trooper.tres")
	var built := BattleFactory.from_scenario(_scenario(result, trooper), _rules, 1)
	assert_true(built.is_ok(), str(built.errors))


## Review Focus 1: max_footprint 3 on a small map.
func test_max_footprint_3_small_reaches_zones_and_sites_or_falls_back() -> void:
	for seed_value in [1, 2, 3]:
		var result := _generator().generate(_request(_rich_preset(), 3, seed_value))
		assert_true(result.map.validate().is_empty())
		if not result.used_fallback:
			assert_true(result.metrics.connected[3], "seed %d: 3x3 crosses" % seed_value)
			for i in result.sites.size():
				assert_true(result.metrics.site_reachable[i], "seed %d: site %d reachable" % [seed_value, i])
		var titan: UnitDef = load("res://data/units/titan.tres")
		var built := BattleFactory.from_scenario(_scenario(result, titan), _rules, 1)
		assert_true(built.is_ok(), "seed %d: %s" % [seed_value, built.errors])


# --- the repairs --------------------------------------------------------------------------------

func test_carve_opens_a_full_wall() -> void:
	var ctx := _ctx(FULL_WALL_ROWS, _base_preset())
	var ends: Array[Vector2i] = [ctx.zones[0][0], ctx.zones[1][0]]
	var issue := MapIssue.create(&"connectivity", MapIssue.CARVE, 1, ends, "")
	assert_true(CarveRepair.new().apply(ctx, issue))
	assert_true(_measurer.measure(ctx).connected[1])
	assert_true(_symmetric(ctx.canvas))


func test_carve_reaches_a_walled_in_site() -> void:
	var ctx := _ctx(SEALED_SITE_ROWS, _base_preset())
	assert_false(_measurer.measure(ctx).site_reachable[0])
	var site: Array[Vector2i] = [ctx.sites[0].cell]
	var issue := MapIssue.create(&"objective_access", MapIssue.CARVE, 1, site, "")
	assert_true(CarveRepair.new().apply(ctx, issue))
	assert_true(_measurer.measure(ctx).site_reachable[0])
	assert_true(_symmetric(ctx.canvas))


func test_carve_opens_the_corners_of_a_diagonal_step() -> void:
	var ctx := _ctx(DIAGONAL_ROWS, _base_preset())
	assert_false(_measurer.measure(ctx).connected[1], "no corner cutting through the diagonal chain")
	var ends: Array[Vector2i] = [ctx.zones[0][0], ctx.zones[1][0]]
	var issue := MapIssue.create(&"connectivity", MapIssue.CARVE, 1, ends, "")
	assert_true(CarveRepair.new().apply(ctx, issue))
	for corner in [Vector2i(6, 2), Vector2i(5, 3), Vector2i(7, 3), Vector2i(6, 4)]:
		assert_eq(ctx.canvas.terrain_at(corner), TerrainRole.OPEN, "corner %s opened" % corner)
	assert_eq(ctx.canvas.terrain_at(Vector2i(6, 1)), TerrainRole.HIGH_OBSTACLE, "nothing else in the band")
	assert_true(_measurer.measure(ctx).connected[1])
	assert_true(_symmetric(ctx.canvas))


## Review Important: ShapeCheck raises one issue per violated range, and every one of them reaches the repair in
## the same round. Re-threshold reads the round's metrics, so it must act once per measurement: a repeat changes
## nothing (no compounded nudge).
func test_two_violated_shape_ranges_nudge_once_per_round() -> void:
	var preset := _base_preset()
	preset.lanes = MapGenLanes.create(Vector2i(1, 1))
	preset.fill_weights[TerrainRole.HIGH_OBSTACLE] = 20
	preset.smoothing_rounds = 0
	preset.constraints = MapGenConstraints.new()
	preset.constraints.open_pct = Vector2i(88, 100)
	preset.constraints.blocking_pct = Vector2i(0, 6)
	preset.max_attempts = 1
	preset.max_repair_rounds = 3
	var spy := SpyRepair.new(RethresholdRepair.new())
	var generator := _generator()
	generator.register_repair(MapIssue.RETHRESHOLD, spy)
	var result := generator.generate(_request(preset, 1, 6))
	var changed_total := 0
	var repeated := false
	var i := 0
	while i < spy.calls.size():
		var j := i
		var changed := 0
		while j < spy.calls.size() and spy.calls[j]["metrics"] == spy.calls[i]["metrics"]:
			if spy.calls[j]["changed"]:
				changed += 1
			j += 1
		assert_lte(changed, 1, "at most one nudge per measurement")
		if j - i >= 2:
			repeated = true
			assert_eq(spy.calls[j - 1]["weights"], spy.calls[i]["weights"], "a repeat leaves the weights alone")
		changed_total += changed
		i = j
	assert_true(repeated, "a round raised more than one shape issue")
	assert_eq(result.metrics.repairs.count("shape→rethreshold"), changed_total, "only real changes are logged")
	assert_false(result.used_fallback, "a single nudge per round converges")
	assert_lte(result.metrics.blocking_pct, 6)
	assert_gte(result.metrics.open_pct, 88)


func test_carve_with_nothing_to_open_reports_no_change() -> void:
	var ctx := _ctx(OPEN_ROWS, _base_preset())
	var ends: Array[Vector2i] = [ctx.zones[0][0], ctx.zones[1][0]]
	var issue := MapIssue.create(&"connectivity", MapIssue.CARVE, 1, ends, "")
	assert_false(CarveRepair.new().apply(ctx, issue))


func test_widen_opens_a_one_wide_gap_to_the_front_width() -> void:
	var preset := _base_preset()
	preset.constraints = MapGenConstraints.new()
	preset.constraints.min_front_width = 3
	var ctx := _ctx(GAP_ROWS, preset)
	var before := _measurer.measure(ctx)
	assert_eq(before.front_width, 1)
	var issues := FrontWidthCheck.new().evaluate(before, ctx)
	assert_eq(issues.size(), 1)
	assert_true(WidenRepair.new().apply(ctx, issues[0]))
	assert_gte(_measurer.measure(ctx).front_width, 3)
	assert_true(_symmetric(ctx.canvas))


func test_thicken_blocks_free_cells_but_keeps_the_allowed_gap() -> void:
	var preset := _base_preset()
	preset.constraints = MapGenConstraints.new()
	preset.constraints.choke_width = Vector2i(1, 3)
	var ctx := _ctx(OPEN_ROWS, preset)
	var column: Array[Vector2i] = []
	for y in 7:
		column.append(Vector2i(6, y))
	var issue := MapIssue.create(&"choke_width", MapIssue.THICKEN, 1, column, "")
	assert_true(ThickenRepair.new().apply(ctx, issue))
	for y in [2, 3, 4]:
		assert_eq(ctx.canvas.terrain_at(Vector2i(6, y)), TerrainRole.OPEN, "gap row %d stays open" % y)
	assert_eq(ctx.canvas.terrain_at(Vector2i(6, 0)), TerrainRole.HIGH_OBSTACLE)
	assert_eq(ctx.canvas.terrain_at(Vector2i(5, 0)), TerrainRole.HIGH_OBSTACLE, "a free neighbour")
	assert_eq(ctx.canvas.terrain_at(Vector2i(1, 0)), TerrainRole.OPEN, "deploy cells are never blocked")
	var after := _measurer.measure(ctx)
	assert_true(after.connected[1])
	assert_true(_symmetric(ctx.canvas))


func test_rethreshold_nudges_fill_toward_the_range() -> void:
	var preset := _base_preset()
	preset.lanes = MapGenLanes.create(Vector2i(1, 1))
	preset.fill_weights[TerrainRole.HIGH_OBSTACLE] = 5
	preset.smoothing_rounds = 0
	preset.constraints = MapGenConstraints.new()
	preset.constraints.blocking_pct = Vector2i(20, 100)
	var ctx := _generator().build_attempt(_request(preset, 1, 4), 0)
	ctx.metrics = _measurer.measure(ctx)
	var before := ctx.metrics.blocking_pct
	assert_lt(before, 20)
	assert_true(RethresholdRepair.new().apply(ctx, ShapeCheck.new().evaluate(ctx.metrics, ctx)[0]))
	assert_gt(ctx.fill_weights[TerrainRole.HIGH_OBSTACLE], 5)
	assert_eq(preset.fill_weights[TerrainRole.HIGH_OBSTACLE], 5, "the preset is never changed")
	assert_gt(_measurer.measure(ctx).blocking_pct, before)
	assert_true(_symmetric(ctx.canvas))


func test_deepen_zone_adds_a_column_to_both_zones_and_is_bounded() -> void:
	var ctx := _generator().build_attempt(_request(_base_preset(), 1, 1), 0)
	var size := ctx.canvas.size
	var before: int = ctx.zones[0].size()
	var none: Array[Vector2i] = []
	var issue := MapIssue.create(&"capacity", MapIssue.DEEPEN_ZONE, 0, none, "")
	var repair := DeepenZoneRepair.new()
	assert_true(repair.apply(ctx, issue))
	assert_eq(ctx.zones[0].size(), before + size.y)
	assert_eq(ctx.zones[1].size(), ctx.zones[0].size())
	assert_true(ctx.zones[0].has(Vector2i(2, 0)))
	assert_true(ctx.zones[1].has(Vector2i(size.x - 3, size.y - 1)))
	assert_eq(ctx.canvas.role_at(Vector2i(2, 5)), CellRole.DEPLOY)
	var rounds := 0
	while repair.apply(ctx, issue):
		rounds += 1
		assert_lt(rounds, 20, "bounded")
	var depth := 0
	for cell: Vector2i in ctx.zones[0]:
		depth = maxi(depth, cell.x + 1)
	assert_eq(depth, (size.x - 1) / 2 - 1)
	assert_true(_symmetric(ctx.canvas))


func test_add_lane_carves_a_lane_away_from_the_routes() -> void:
	var preset := _sealed_preset()
	preset.barriers.clear()
	preset.barriers.append(MapGenAreaRule.create(Rect2i(300, 0, 400, 1000)))
	var ctx := _generator().build_attempt(_request(preset, 1, 2), 0)
	ctx.metrics = _measurer.measure(ctx)
	var routes := ctx.metrics.routes_small
	assert_eq(routes, 1, "one lane through the big barrier")
	var none: Array[Vector2i] = []
	var issue := MapIssue.create(&"routes", MapIssue.ADD_LANE, 1, none, "")
	assert_true(AddLaneRepair.new(LaneStep.new()).apply(ctx, issue))
	assert_gt(_measurer.measure(ctx).routes_small, routes)
	assert_true(_symmetric(ctx.canvas))
