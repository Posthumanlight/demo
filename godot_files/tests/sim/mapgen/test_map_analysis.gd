extends GutTest
## Map analysis primitives (docs/design/procedural-battle-maps.md §6, §6.2, §6.6): the probe board, the anchor
## graph per unit size (real movement rules), the vertex min cut, distinct routes and the deployment packer.

const WALL_GAPS := [
	".....W.....",
	"...........",
	".....W.....",
	".....W.....",
	".....W.....",
	"...........",
	".....W.....",
]

const OPEN := [
	"...........",
	"...........",
	"...........",
	"...........",
	"...........",
	"...........",
	"...........",
]

## Two lanes (rows 0–1 and 5–6) separated by a wall block 3 rows thick.
const TWO_LANES := [
	"...........",
	"...........",
	"...WWWWW...",
	"...WWWWW...",
	"...WWWWW...",
	"...........",
	"...........",
]

## One corridor 4 cells wide between two walls.
const CORRIDOR := [
	"WWWWWWWWWWW",
	"...........",
	"...........",
	"...........",
	"...........",
	"WWWWWWWWWWW",
]

var _builder := BattleBuilder.new()
var _pathfinder := Pathfinder.new(MovementRulesFactory.new())


func _board(rows: Array) -> ProbeBoard:
	var parsed := AsciiMapParser.parse(PackedStringArray(rows), _builder.legend())
	assert_true(parsed.is_ok(), "fixture parses: %s" % [parsed.errors])
	return ProbeBoard.new(parsed.value, _builder.rules())


func _graph(rows: Array, size: int) -> AnchorGraph:
	return AnchorGraph.new(_board(rows), size, _pathfinder)


## Every cell with x in [x0, x1] on a board of `height` rows, row-major.
func _columns(x0: int, x1: int, height: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in height:
		for x in range(x0, x1 + 1):
			out.append(Vector2i(x, y))
	return out


func _west() -> Array[Vector2i]:
	return _columns(0, 1, 7)


func _east() -> Array[Vector2i]:
	return _columns(9, 10, 7)


# --- ProbeBoard ---------------------------------------------------------------------------------

func test_probe_board_has_no_units_and_caches_probes_per_size() -> void:
	var board := _board(OPEN)
	assert_eq(board.state.sorted_units().size(), 0)
	assert_eq(board.state.grid.width, 11)
	var probe := board.probe(2)
	assert_eq(probe.size(), 2)
	assert_eq(probe.movement_mode(), UnitDef.MODE_GROUND)
	assert_same(board.probe(2), probe)
	assert_eq(board.probe(1).size(), 1)


# --- AnchorGraph --------------------------------------------------------------------------------

func test_anchors_are_valid_positions_row_major() -> void:
	var g := _graph(WALL_GAPS, 2)
	var anchors := g.anchors()
	assert_true(anchors.has(Vector2i(3, 0)))
	assert_false(anchors.has(Vector2i(4, 0)), "footprint covers the wall at (5, 0)")
	assert_false(anchors.has(Vector2i(10, 0)), "footprint out of bounds")
	assert_eq(anchors[0], Vector2i(0, 0))
	assert_eq(anchors[1], Vector2i(1, 0))
	assert_eq(g.index_of(Vector2i(1, 0)), 1)
	assert_eq(g.index_of(Vector2i(4, 0)), -1)


func test_neighbours_in_direction_order_with_step_costs() -> void:
	var g := _graph(OPEN, 1)
	# From the top-left corner: E (2), SE (3), S (2), in GridMath.DIRECTIONS order.
	assert_eq(g.neighbours(Vector2i(0, 0)), [[Vector2i(1, 0), 2], [Vector2i(1, 1), 3], [Vector2i(0, 1), 2]])


func test_neighbours_respect_no_corner_cutting() -> void:
	var g := _graph(WALL_GAPS, 1)
	var targets: Array[Vector2i] = []
	for n: Array in g.neighbours(Vector2i(4, 0)):
		targets.append(n[0])
	assert_true(targets.has(Vector2i(4, 1)))
	assert_false(targets.has(Vector2i(5, 1)), "diagonal past the wall corner at (5, 0)")


func test_costs_from_open_strip_is_two_per_orthogonal_step() -> void:
	var g := _graph(["......"], 1)
	var costs := g.costs_from([Vector2i(0, 0)])
	for x in 6:
		assert_eq(costs[Vector2i(x, 0)], 2 * x, "x %d" % x)


func test_costs_from_rough_strip_doubles_step_costs() -> void:
	var g := _graph([",,,,,,"], 1)
	var costs := g.costs_from([Vector2i(0, 0)])
	for x in 6:
		assert_eq(costs[Vector2i(x, 0)], 4 * x, "x %d (TerrainCostRule x2)" % x)


func test_costs_from_matches_pathfinder_search_on_the_empty_board() -> void:
	for rows: Array in [WALL_GAPS, TWO_LANES]:
		for size in [1, 2]:
			var g := _graph(rows, size)
			var sources := g.anchors_inside(_west())
			var reach := _pathfinder.search(g.board.state, g.probe, sources, Pathfinder.UNLIMITED)
			var expected: Dictionary[Vector2i, int] = {}
			for anchor in sources:
				expected[anchor] = 0
			for anchor in reach.reachable_anchors():
				expected[anchor] = reach.cost_to(anchor)
			var costs := g.costs_from(_west())
			assert_eq(costs.size(), expected.size(), "size %d" % size)
			for anchor in expected:
				assert_eq(costs.get(anchor, -1), expected[anchor], "size %d anchor %s" % [size, anchor])


func test_costs_from_sources_are_anchors_inside_the_cells() -> void:
	var g := _graph(OPEN, 2)
	var costs := g.costs_from(_columns(0, 1, 7))
	assert_eq(costs[Vector2i(0, 0)], 0)
	assert_eq(costs[Vector2i(0, 5)], 0)
	assert_eq(costs[Vector2i(1, 0)], 2, "(1, 0) sticks out of the columns, so it is not a source")
	assert_eq(costs[Vector2i(9, 0)], 18)


func test_wall_gaps_disconnect_size_two() -> void:
	var g := _graph(WALL_GAPS, 2)
	var costs := g.costs_from(_west())
	assert_true(costs.has(Vector2i(3, 0)), "the west side is reachable")
	for y in 6:
		assert_false(costs.has(Vector2i(9, y)), "far zone anchor (9, %d)" % y)
	assert_eq(MinCut.vertex_cut(g, g.anchors_inside(_west()), g.anchors_inside(_east())), [])


func test_wall_gaps_size_one_is_connected() -> void:
	var g := _graph(WALL_GAPS, 1)
	var costs := g.costs_from(_west())
	assert_true(costs.has(Vector2i(10, 6)))


# --- MinCut -------------------------------------------------------------------------------------

func test_vertex_cut_of_wall_with_two_gaps_is_two() -> void:
	var g := _graph(WALL_GAPS, 1)
	var cut := MinCut.vertex_cut(g, g.anchors_inside(_west()), g.anchors_inside(_east()))
	assert_eq(cut.size(), 2)
	# The residual search from the sources stops at the first saturated cells: the only way into each gap is
	# straight from the west (the diagonals cut the wall's corners), so the cut is the cell before each gap.
	assert_eq(cut, [Vector2i(4, 1), Vector2i(4, 5)])


func test_vertex_cut_of_open_field_is_its_height() -> void:
	var g := _graph(OPEN, 1)
	var cut := MinCut.vertex_cut(g, g.anchors_inside(_west()), g.anchors_inside(_east()))
	assert_eq(cut.size(), 7)


func test_vertex_cut_of_a_large_open_map_is_its_height() -> void:
	var rows: Array = []
	for y in 17:
		rows.append(".".repeat(25))
	var g := _graph(rows, 1)
	var sources := g.anchors_inside(_columns(0, 1, 17))
	var sinks := g.anchors_inside(_columns(23, 24, 17))
	var cut := MinCut.vertex_cut(g, sources, sinks)
	assert_eq(cut.size(), 17)


# --- RouteFinder --------------------------------------------------------------------------------

func test_open_field_is_one_route() -> void:
	var g := _graph(OPEN, 1)
	var routes := RouteFinder.routes(g, _west(), _east(), 3, 50, 4)
	assert_eq(routes.size(), 1)
	# Ties between equally cheap end anchors go to the one nearest the target zone's centre: row 3.
	var path: Array[Vector2i] = routes[0]
	assert_eq(path[path.size() - 1], Vector2i(9, 3))
	assert_eq(path[0], Vector2i(1, 3))


func test_corridor_four_wide_is_one_route() -> void:
	var g := _graph(CORRIDOR, 1)
	var routes := RouteFinder.routes(g, _columns(0, 1, 6), _columns(9, 10, 6), 3, 50, 4)
	assert_eq(routes.size(), 1, "the second candidate lies within separation of the first: not distinct")
	# Even with a huge slack (its real cost is the same 16), a candidate with no anchor beyond `separation` of
	# the first route is not a new route.
	assert_eq(RouteFinder.routes(g, _columns(0, 1, 6), _columns(9, 10, 6), 3, 2000, 4).size(), 1)


func test_two_lanes_are_two_routes() -> void:
	var g := _graph(TWO_LANES, 1)
	var routes := RouteFinder.routes(g, _west(), _east(), 3, 50, 4)
	assert_eq(routes.size(), 2)
	for cell: Vector2i in routes[0]:
		assert_true(cell.y <= 1, "first route in the north lane: %s" % cell)
	for cell: Vector2i in routes[1]:
		assert_true(cell.y >= 5, "second route in the south lane: %s" % cell)


func test_routes_stop_at_max_routes_plus_one() -> void:
	var g := _graph(TWO_LANES, 1)
	assert_eq(RouteFinder.routes(g, _west(), _east(), 3, 50, 1).size(), 2)
	# separation 0 penalises only the path itself, so parallel rows count until the cap.
	assert_eq(RouteFinder.routes(g, _west(), _east(), 0, 50, 2).size(), 3)


func test_no_route_between_disconnected_zones() -> void:
	var g := _graph(WALL_GAPS, 2)
	assert_eq(RouteFinder.routes(g, _west(), _east(), 3, 50, 4), [])


# --- DeployPacker -------------------------------------------------------------------------------

func _zone_3x13() -> Array[Vector2i]:
	return _columns(0, 2, 13)


func _all_passable() -> Callable:
	return func(_cell: Vector2i) -> bool: return true


func test_pack_facing_east_fills_front_columns_first() -> void:
	var sizes: Array[int] = [3, 1, 1, 2]
	# Order: the 3 (index 0), the 2 (index 3), then the 1s (index 1, 2). Candidate anchors by x descending
	# (east is the front), then y ascending.
	# 3: only x 0 fits a 3-wide footprint -> (0, 0), covering y 0–2.
	# 2: x 1 first; y 0, 1, 2 overlap the 3 -> (1, 3), covering x 1–2, y 3–4.
	# 1, 1: x 2 first; y 0–4 are taken -> (2, 5), then (2, 6).
	var anchors := DeployPacker.pack(_zone_3x13(), _all_passable(), sizes, true)
	assert_eq(anchors, [Vector2i(0, 0), Vector2i(2, 5), Vector2i(2, 6), Vector2i(1, 3)])


func test_pack_facing_west_fills_low_x_first() -> void:
	var sizes: Array[int] = [3, 1, 1, 2]
	# 3 -> (0, 0); 2: x 0 first, y 0–2 overlap -> (0, 3); 1s: x 0, y 0–4 taken -> (0, 5), (0, 6).
	var anchors := DeployPacker.pack(_zone_3x13(), _all_passable(), sizes, false)
	assert_eq(anchors, [Vector2i(0, 0), Vector2i(0, 5), Vector2i(0, 6), Vector2i(0, 3)])


func test_pack_facing_west_with_y_descending_mirrors_the_east_facing_pack_through_the_centre() -> void:
	var sizes: Array[int] = [3, 1, 1, 2]
	var east := DeployPacker.pack(_zone_3x13(), _all_passable(), sizes, true)
	# The same zone turned half a turn (x -> 2 - x, y -> 12 - y): each anchor is the image of its footprint.
	var west := DeployPacker.pack(_zone_3x13(), _all_passable(), sizes, false, true)
	assert_eq(west.size(), sizes.size())
	for i in sizes.size():
		var s := sizes[i]
		assert_eq(west[i], Vector2i(3 - s - east[i].x, 13 - s - east[i].y), "stack %d" % i)


func test_pack_avoids_impassable_cells() -> void:
	var sizes: Array[int] = [3]
	var passable := func(cell: Vector2i) -> bool: return cell != Vector2i(1, 1)
	# Footprints at y 0 and y 1 cover (1, 1), so the 3 goes to (0, 2).
	assert_eq(DeployPacker.pack(_zone_3x13(), passable, sizes, true), [Vector2i(0, 2)])


func test_pack_returns_empty_when_it_does_not_fit() -> void:
	var five_big: Array[int] = [3, 3, 3, 3, 3]
	assert_eq(DeployPacker.pack(_zone_3x13(), _all_passable(), five_big, true), [])
	var four_big: Array[int] = [3, 3, 3, 3]
	assert_eq(DeployPacker.pack(_zone_3x13(), _all_passable(), four_big, true).size(), 4)


func test_fits() -> void:
	assert_true(DeployPacker.fits(_zone_3x13(), _all_passable(), 3))
	assert_false(DeployPacker.fits(_zone_3x13(), _all_passable(), 4))
	var none := func(_cell: Vector2i) -> bool: return false
	assert_false(DeployPacker.fits(_zone_3x13(), none, 1))
