extends GutTest
## The measurer (MapMetrics from a MapGenContext) and the checks that turn metrics into issues
## (docs/design/procedural-battle-maps.md §6, §7). Fixtures are given cell by cell: `1` / `2` zone cells,
## `*` a site tile.

const OPEN := [
	"11.........22",
	"11.........22",
	"11.........22",
	"11.........22",
	"11.........22",
	"11.........22",
	"11.........22",
]

## A wall across the middle column with a single 1-wide gap on the centre row.
const GAP := [
	"11....W....22",
	"11....W....22",
	"11....W....22",
	"11.........22",
	"11....W....22",
	"11....W....22",
	"11....W....22",
]

## The wall column is low walls: they block movement, not sight.
const LOW_WALL := [
	"11....w....22",
	"11....w....22",
	"11....w....22",
	"11....w....22",
	"11....w....22",
	"11....w....22",
	"11....w....22",
]

const FULL_WALL := [
	"11....W....22",
	"11....W....22",
	"11....W....22",
	"11....W....22",
	"11....W....22",
	"11....W....22",
	"11....W....22",
]

## Two lanes (rows 0-1 and 5-6) around a wall block.
const TWO_LANES := [
	"11.........22",
	"11.........22",
	"11.WWWWWWW.22",
	"11.WWWWWWW.22",
	"11.WWWWWWW.22",
	"11.........22",
	"11.........22",
]

const OPEN_CENTRE_SITE := [
	"11.........22",
	"11.........22",
	"11.........22",
	"11....*....22",
	"11.........22",
	"11.........22",
	"11.........22",
]

## A site much nearer the west zone than the east one.
const OPEN_OFF_SITE := [
	"11.........22",
	"11.........22",
	"11.........22",
	"11..*......22",
	"11.........22",
	"11.........22",
	"11.........22",
]

## Two sites that are POINT images of each other: (4, 1) and (8, 5).
const IMAGE_PAIR := [
	"11.........22",
	"11..*......22",
	"11.........22",
	"11.........22",
	"11.........22",
	"11......*..22",
	"11.........22",
]

## IMAGE_PAIR with a wall (not mirrored) between zone 0 and site (4, 1).
const IMAGE_PAIR_WALLED := [
	"11.W.......22",
	"11.W*......22",
	"11.W.......22",
	"11.W.......22",
	"11.........22",
	"11......*..22",
	"11.........22",
]

## A site walled in on all sides.
const WALLED_SITE := [
	"11.........22",
	"11.........22",
	"11...WWW...22",
	"11...W*W...22",
	"11...WWW...22",
	"11.........22",
	"11.........22",
]

var _rules: RulesData = BattleBuilder.new().rules()
var _measurer := MapMeasurer.new(_rules, Pathfinder.new(MovementRulesFactory.new()))


func _preset(constraints: Dictionary = {}) -> MapGenPreset:
	var preset := MapGenPreset.new()
	preset.constraints = MapGenConstraints.new()
	for key: String in constraints:
		preset.constraints.set(key, constraints[key])
	return preset


func _ctx(rows: Array, constraints: Dictionary = {}, max_footprint := 1) -> MapGenContext:
	return MapGenFixtures.context_from_ascii(PackedStringArray(rows), _preset(constraints), max_footprint)


func _issues(ctx: MapGenContext) -> Array[MapIssue]:
	var metrics := _measurer.measure(ctx)
	var out: Array[MapIssue] = []
	for check in MapChecks.default():
		out.append_array(check.evaluate(metrics, ctx))
	return out


## The distinct check ids that failed, sorted.
func _failed(ctx: MapGenContext) -> Array:
	var ids: Array = []
	for issue in _issues(ctx):
		if not ids.has(String(issue.check)):
			ids.append(String(issue.check))
	ids.sort()
	return ids


func _repairs(ctx: MapGenContext, check: StringName) -> Array:
	var out: Array = []
	for issue in _issues(ctx):
		if issue.check == check:
			out.append(String(issue.repair))
	return out


# --- MapChecks ----------------------------------------------------------------------------------

func test_default_checks_are_in_the_spec_order() -> void:
	var classes: Array = []
	for check in MapChecks.default():
		classes.append(check.get_script().get_global_name())
	assert_eq(classes, [&"ConnectivityCheck", &"CapacityCheck", &"RouteCheck", &"ChokeWidthCheck",
			&"FrontWidthCheck", &"ShapeCheck", &"ObjectiveAccessCheck", &"ContactTurnsCheck", &"FairnessCheck"])


func test_a_good_map_passes_every_check() -> void:
	var ctx := _ctx(OPEN_CENTRE_SITE, {"contact_turns": Vector2i(1, 4), "choke_width": Vector2i(0, 0)})
	assert_eq(_failed(ctx), [])


# --- one fixture per check ----------------------------------------------------------------------

func test_connectivity_failure_carves() -> void:
	var ctx := _ctx(FULL_WALL, {"min_routes": 0, "min_front_width": 0})
	assert_eq(_failed(ctx), ["connectivity"])
	assert_eq(_repairs(ctx, &"connectivity"), ["carve"])
	assert_eq(_issues(ctx)[0].size, 1)


func test_capacity_failure_deepens_the_zone() -> void:
	var ctx := _ctx(OPEN)
	ctx.request.deploy_area = [10, 10]
	assert_eq(_failed(ctx), ["capacity"])
	assert_eq(_repairs(ctx, &"capacity"), ["deepen_zone", "deepen_zone"])


func test_too_few_routes_adds_a_lane() -> void:
	var ctx := _ctx(OPEN, {"min_routes": 3})
	assert_eq(_failed(ctx), ["routes"])
	assert_eq(_repairs(ctx, &"routes"), ["add_lane"])


func test_too_few_large_routes_adds_a_lane() -> void:
	var ctx := _ctx(GAP, {"min_routes_large": 1}, 2)
	assert_eq(_failed(ctx), ["connectivity", "routes"])
	assert_eq(_repairs(ctx, &"routes"), ["add_lane"])
	assert_eq(_issues(ctx).filter(func(i: MapIssue) -> bool: return i.check == &"routes")[0].size, 2)


func test_too_many_routes_thickens() -> void:
	var ctx := _ctx(TWO_LANES, {"min_routes": 1, "max_routes": 1})
	assert_eq(_failed(ctx), ["routes"])
	assert_eq(_repairs(ctx, &"routes"), ["thicken"])
	var issue: MapIssue = _issues(ctx)[0]
	assert_false(issue.cells.is_empty(), "the extra route's narrowest cells")


func test_two_lanes_count_as_two_routes() -> void:
	var metrics := _measurer.measure(_ctx(TWO_LANES, {"max_routes": 4}))
	assert_eq(metrics.routes_small, 2)
	assert_eq(metrics.route_choke_widths.size(), 2)


func test_narrow_choke_widens() -> void:
	var ctx := _ctx(GAP, {"choke_width": Vector2i(2, 5)})
	assert_eq(_failed(ctx), ["choke_width"])
	assert_eq(_repairs(ctx, &"choke_width"), ["widen"])
	assert_true(_issues(ctx)[0].cells.has(Vector2i(6, 3)), "the gap cell is in the narrowest cross-section")


func test_wide_choke_thickens() -> void:
	var ctx := _ctx(OPEN, {"choke_width": Vector2i(1, 3)})
	assert_eq(_failed(ctx), ["choke_width"])
	assert_eq(_repairs(ctx, &"choke_width"), ["thicken"])


func test_narrow_front_widens_at_the_min_cut() -> void:
	var ctx := _ctx(GAP, {"min_front_width": 2})
	assert_eq(_failed(ctx), ["front_width"])
	assert_eq(_repairs(ctx, &"front_width"), ["widen"])
	# The cut nearest the west zone is the one cell in front of the gap.
	assert_eq(_issues(ctx)[0].cells, [Vector2i(5, 3)] as Array[Vector2i])


func test_shape_out_of_range_rethresholds() -> void:
	var ctx := _ctx(OPEN, {"open_pct": Vector2i(0, 50)})
	assert_eq(_failed(ctx), ["shape"])
	assert_eq(_repairs(ctx, &"shape"), ["rethreshold"])
	assert_eq(_failed(_ctx(OPEN, {"blocking_pct": Vector2i(5, 100)})), ["shape"])
	assert_eq(_failed(_ctx(OPEN, {"rough_pct": Vector2i(5, 100)})), ["shape"])


func test_long_sightline_rethresholds() -> void:
	var ctx := _ctx(OPEN, {"max_sightline": 5})
	assert_eq(_failed(ctx), ["shape"])
	assert_eq(_repairs(ctx, &"shape"), ["rethreshold"])


func test_unreachable_site_carves_to_it() -> void:
	var ctx := _ctx(WALLED_SITE)
	assert_eq(_failed(ctx), ["objective_access"])
	assert_eq(_repairs(ctx, &"objective_access"), ["carve"])
	assert_eq(_issues(ctx)[0].cells, [Vector2i(6, 3)] as Array[Vector2i])


func test_contact_turns_out_of_range_rerolls() -> void:
	var ctx := _ctx(OPEN, {"contact_turns": Vector2i(3, 6)})
	assert_eq(_failed(ctx), ["contact_turns"])
	assert_eq(_repairs(ctx, &"contact_turns"), ["reroll"])


func test_asymmetric_objective_costs_reroll() -> void:
	var ctx := _ctx(OPEN_OFF_SITE)
	assert_eq(_failed(ctx), ["fairness"])
	assert_eq(_repairs(ctx, &"fairness"), ["reroll"])
	var metrics := _measurer.measure(ctx)
	assert_eq(metrics.objective_costs[1], [[6, 14]])


## A POINT image pair of sites (flank-style): each site is nearer one zone, but site i from zone 0 costs what its
## image costs from zone 1, so the map is fair.
func test_symmetric_image_pair_of_sites_is_fair() -> void:
	var ctx := _ctx(IMAGE_PAIR)
	var metrics := _measurer.measure(ctx)
	assert_eq(metrics.objective_costs[1], [[6, 14], [14, 6]], "per-site costs differ by design")
	assert_eq(_failed(ctx), [])


## The same pair on a map that is not symmetric: site 0 is walled off from zone 0, its image is not.
func test_asymmetric_image_pair_rerolls() -> void:
	var ctx := _ctx(IMAGE_PAIR_WALLED)
	assert_true(_failed(ctx).has("fairness"))
	assert_true(_repairs(ctx, &"fairness").has("reroll"))


func test_fairness_tolerance_is_respected() -> void:
	var ctx := _ctx(OPEN_OFF_SITE, {"fairness_tolerance": 8})
	assert_eq(_failed(ctx), [])


func test_unequal_exposure_rerolls() -> void:
	# The guard reads the measured spread; exact symmetry never produces one, so set it by hand.
	var ctx := _ctx(OPEN)
	var metrics := _measurer.measure(ctx)
	metrics.exposure = [100, 80]
	var ids: Array = []
	for issue in FairnessCheck.new().evaluate(metrics, ctx):
		ids.append(String(issue.repair))
	assert_eq(ids, ["reroll"])


# --- MapMeasurer values -------------------------------------------------------------------------

func test_connectivity_per_size_behind_one_wide_gaps() -> void:
	var metrics := _measurer.measure(_ctx(GAP, {}, 2))
	assert_true(metrics.connected[1])
	assert_false(metrics.connected[2])
	assert_eq(metrics.front_width, 1)
	assert_eq(metrics.min_cut_cells, [Vector2i(5, 3)] as Array[Vector2i])
	assert_eq(metrics.routes_small, 1)
	assert_eq(metrics.routes_large, 0)


func test_contact_cost_and_turns() -> void:
	var metrics := _measurer.measure(_ctx(OPEN, {}, 2))
	assert_eq(metrics.contact_cost[1], [20, 20])
	assert_eq(metrics.contact_cost[2], [22, 22])
	assert_eq(metrics.contact_turns, 2)


func test_objective_costs_and_reachability() -> void:
	var metrics := _measurer.measure(_ctx(OPEN_CENTRE_SITE, {}, 2))
	assert_eq(metrics.objective_costs[1], [[10, 10]])
	assert_true(metrics.site_reachable[0])
	var blocked := _measurer.measure(_ctx(WALLED_SITE))
	assert_false(blocked.site_reachable[0])
	assert_eq(blocked.objective_costs[1], [[-1, -1]])


func test_site_reachable_for_small_units_only() -> void:
	# A 1-wide corridor into the site: reachable for size 1, not for size 2.
	var rows := [
		"11.........22",
		"11.........22",
		"11...WWW...22",
		"11....*....22",
		"11...WWW...22",
		"11.........22",
		"11.........22",
	]
	var metrics := _measurer.measure(_ctx(rows, {}, 2))
	assert_true(metrics.connected[1])
	assert_true(metrics.connected[2])
	assert_false(metrics.site_reachable[0])
	assert_eq(metrics.site_blocked_size[0], 2)


func test_shape_percentages() -> void:
	var metrics := _measurer.measure(_ctx(GAP))
	assert_eq(metrics.blocking_pct, 6 * 100 / 91)
	assert_eq(metrics.open_pct, 85 * 100 / 91)
	assert_eq(metrics.rough_pct, 0)


func test_sightline_through_the_centre_column() -> void:
	assert_eq(_measurer.measure(_ctx(OPEN)).max_sightline, 13)
	assert_eq(_measurer.measure(_ctx(GAP)).max_sightline, 13)
	assert_eq(_measurer.measure(_ctx(FULL_WALL)).max_sightline, 0)


func test_low_walls_count_for_neither_sightline_nor_exposure() -> void:
	var metrics := _measurer.measure(_ctx(LOW_WALL))
	assert_eq(metrics.max_sightline, 13)
	assert_eq(metrics.exposure, [100, 100] as Array[int])


func test_exposure() -> void:
	assert_eq(_measurer.measure(_ctx(OPEN)).exposure, [100, 100] as Array[int])
	assert_eq(_measurer.measure(_ctx(FULL_WALL)).exposure, [0, 0] as Array[int])
	var gap := _measurer.measure(_ctx(GAP))
	assert_eq(gap.exposure[0], gap.exposure[1])
	assert_gt(gap.exposure[0], 0)


func test_capacity_needs_room_for_the_largest_footprint() -> void:
	var rows := [
		"1.........2",
		"1.........2",
		"1.........2",
		"1.........2",
	]
	var metrics := _measurer.measure(_ctx(rows, {}, 2))
	assert_eq(metrics.zone_capacity_ok, [false, false] as Array[bool])
	var wide := _measurer.measure(_ctx(OPEN, {}, 2))
	assert_eq(wide.zone_capacity_ok, [true, true] as Array[bool])


func test_touching_zones_record_a_huge_front_without_error() -> void:
	var rows := [
		"1122",
		"1122",
		"1122",
	]
	var metrics := _measurer.measure(_ctx(rows))
	assert_gt(metrics.front_width, 1000)
	assert_true(metrics.min_cut_cells.is_empty())
	assert_eq(metrics.contact_cost[1], [2, 2])


func test_metrics_dict_has_the_new_fields() -> void:
	var d := _measurer.measure(_ctx(OPEN_CENTRE_SITE)).to_dict()
	assert_true(d.has("route_choke_cells"))
	assert_true(d.has("site_blocked_size"))
	assert_eq(JSON.parse_string(JSON.stringify(d)).size(), d.size())


func test_measure_is_deterministic() -> void:
	var a := _measurer.measure(_ctx(TWO_LANES, {"max_routes": 4}, 2)).to_dict()
	var b := _measurer.measure(_ctx(TWO_LANES, {"max_routes": 4}, 2)).to_dict()
	assert_eq(a, b)


func test_large_map_measures_within_budget() -> void:
	var rows: Array = []
	for y in 17:
		var row := "111" + ".".repeat(19) + "222"
		var gap := (y >= 1 and y <= 3) or (y >= 7 and y <= 9) or (y >= 13 and y <= 15)
		if not gap:
			row[12] = "W"
		rows.append(row)
	var ctx := _ctx(rows, {"max_routes": 4}, 3)
	var metrics := _measurer.measure(ctx)
	assert_true(metrics.connected[3])
	assert_eq(metrics.exposure.size(), 2)
