class_name MapMeasurer
extends RefCounted
## Turns a generation context into a MapMetrics report (procedural-battle-maps.md §6). Reachability, costs,
## cuts and routes come from the real movement rules through one ProbeBoard (built per call: it copies the
## terrain, so a board is never reused across canvas edits) and one AnchorGraph per unit size 1..max_footprint.
## No randomness; the result depends only on the canvas, zones and sites.
##
## Conventions worth knowing:
## - `connected[s]`: each zone reaches the other for size s. Sites are tracked apart (`site_reachable`,
##   `site_blocked_size`), so the connectivity and objective-access checks fail independently.
## - A site counts as reached when some reachable anchor's footprint covers the site tile.
## - Zones that touch (a zone anchor is one step from the other zone's) have no vertex cut: `front_width` is
##   TOUCHING_WIDTH and `min_cut_cells` is empty, and MinCut is never called.
## - A route's choke width is its narrowest cross-section: at each path cell outside the zones, the run of
##   anchors through it perpendicular to the route (at most `route_separation` cells each way) is counted;
##   the smallest run is the width and its cells are `route_choke_cells`. This stands in for "the min cut
##   restricted to the route's corridor" at a fraction of the cost.
## - `max_sightline` is the longest run of cells without terrain height >= 1 along a row, through the centre
##   column (0 if the centre cell is blocked), maximised over rows.
## - With `max_routes` 0 the route search is capped at ROUTE_CAP routes.

const CONTACT_MOVE_BUDGET := 10
const ROUTE_CAP := 8
const TOUCHING_WIDTH := 1 << 30
## Line-of-sight height threshold of a height-1 unit.
const EXPOSURE_THRESHOLD := 1
const CAPACITY_PERCENT := 150

var _rules: RulesData
var _pathfinder: Pathfinder


func _init(rules: RulesData, pathfinder: Pathfinder) -> void:
	_rules = rules
	_pathfinder = pathfinder


func measure(ctx: MapGenContext) -> MapMetrics:
	var m := MapMetrics.new()
	m.skipped_site_picks = ctx.skipped_site_picks
	m.centre_fallback_site = ctx.centre_fallback_site
	var board := ProbeBoard.new(ctx.canvas.to_map_def(ctx.request.biome), _rules)
	var graphs: Array[AnchorGraph] = []
	for s in range(1, ctx.max_footprint() + 1):
		graphs.append(AnchorGraph.new(board, s, _pathfinder))
	var constraints := ctx.preset.constraints_or_default()
	_measure_reach(m, ctx, graphs)
	_measure_front(m, ctx, graphs[0])
	_measure_routes(m, ctx, graphs, constraints)
	_measure_shape(m, ctx, board)
	_measure_exposure(m, ctx, board)
	_measure_capacity(m, ctx, board)
	return m


# --- reach, contact and objectives --------------------------------------------------------------

func _measure_reach(m: MapMetrics, ctx: MapGenContext, graphs: Array[AnchorGraph]) -> void:
	var zone0: Array[Vector2i] = ctx.zones[0]
	var zone1: Array[Vector2i] = ctx.zones[1]
	for i in ctx.sites.size():
		m.site_reachable[i] = true
	for graph in graphs:
		var s := graph.unit_size
		var in0 := graph.anchors_inside(zone0)
		var in1 := graph.anchors_inside(zone1)
		var from0 := graph.cost_indices(in0)
		var from1 := graph.cost_indices(in1)
		var c01 := _cheapest_of(graph, from0, in1)
		var c10 := _cheapest_of(graph, from1, in0)
		m.contact_cost[s] = [c01, c10]
		m.connected[s] = c01 != -1 and c10 != -1
		if s == 1:
			m.contact_turns = 0 if c01 == -1 else (c01 + CONTACT_MOVE_BUDGET - 1) / CONTACT_MOVE_BUDGET
		var per_site: Array = []
		for i in ctx.sites.size():
			var tile := ctx.sites[i].cell
			var costs := [_cost_to_tile(graph, from0, tile), _cost_to_tile(graph, from1, tile)]
			per_site.append(costs)
			if (costs[0] == -1 or costs[1] == -1) and m.site_reachable[i]:
				m.site_reachable[i] = false
				m.site_blocked_size[i] = s
		m.objective_costs[s] = per_site


## The lowest cost among `anchors`, -1 if none is reached.
func _cheapest_of(graph: AnchorGraph, costs: PackedInt32Array, anchors: Array[Vector2i]) -> int:
	var best := -1
	for anchor in anchors:
		var c := costs[graph.index_of(anchor)]
		if c != -1 and (best == -1 or c < best):
			best = c
	return best


## The lowest cost of an anchor whose footprint covers `tile`, -1 if none is reached.
func _cost_to_tile(graph: AnchorGraph, costs: PackedInt32Array, tile: Vector2i) -> int:
	var best := -1
	for dy in graph.unit_size:
		for dx in graph.unit_size:
			var i := graph.index_of(tile - Vector2i(dx, dy))
			if i != -1 and costs[i] != -1 and (best == -1 or costs[i] < best):
				best = costs[i]
	return best


# --- front width --------------------------------------------------------------------------------

func _measure_front(m: MapMetrics, ctx: MapGenContext, graph: AnchorGraph) -> void:
	var zone0: Array[Vector2i] = ctx.zones[0]
	var zone1: Array[Vector2i] = ctx.zones[1]
	var sources := graph.anchors_inside(zone0)
	var sinks := graph.anchors_inside(zone1)
	if _touch(graph, sources, sinks):
		m.front_width = TOUCHING_WIDTH
		return
	var cut := MinCut.vertex_cut(graph, sources, sinks)
	m.front_width = cut.size()
	m.min_cut_cells = cut


## True if a source anchor is a sink anchor or one step from one (MinCut has no cut then).
func _touch(graph: AnchorGraph, sources: Array[Vector2i], sinks: Array[Vector2i]) -> bool:
	var sink_mask := PackedByteArray()
	sink_mask.resize(graph.anchors().size())
	sink_mask.fill(0)
	for anchor in sinks:
		sink_mask[graph.index_of(anchor)] = 1
	var offsets := graph.offsets()
	var targets := graph.targets()
	for anchor in sources:
		var i := graph.index_of(anchor)
		if sink_mask[i] == 1:
			return true
		for e in range(offsets[i], offsets[i + 1]):
			if sink_mask[targets[e]] == 1:
				return true
	return false


# --- routes and choke widths --------------------------------------------------------------------

func _measure_routes(m: MapMetrics, ctx: MapGenContext, graphs: Array[AnchorGraph],
		constraints: MapGenConstraints) -> void:
	var zone0: Array[Vector2i] = ctx.zones[0]
	var zone1: Array[Vector2i] = ctx.zones[1]
	var limit := constraints.max_routes if constraints.max_routes > 0 else ROUTE_CAP
	var small := _capped(RouteFinder.routes(graphs[0], zone0, zone1, constraints.route_separation,
			constraints.route_slack_pct, limit), constraints.max_routes)
	m.routes_small = small.size()
	m.route_paths = small
	var in_zone: Dictionary[Vector2i, bool] = {}
	for cell in zone0:
		in_zone[cell] = true
	for cell in zone1:
		in_zone[cell] = true
	for path: Array in small:
		var section := _cross_section(graphs[0], path, in_zone, constraints.route_separation)
		m.route_choke_widths.append(section.size())
		m.route_choke_cells.append(section)
	if graphs.size() == 1:
		m.routes_large = m.routes_small
		return
	m.routes_large = _capped(RouteFinder.routes(graphs[graphs.size() - 1], zone0, zone1,
			constraints.route_separation, constraints.route_slack_pct, limit), constraints.max_routes).size()


## RouteFinder stops at max_routes + 1 on its own; without a cap, ROUTE_CAP is a hard ceiling.
func _capped(routes: Array, max_routes: int) -> Array:
	if max_routes == 0 and routes.size() > ROUTE_CAP:
		routes.resize(ROUTE_CAP)
	return routes


## The narrowest cross-section of `path` outside the zones: its cells, row-major. Empty if the whole path is
## inside the zones.
func _cross_section(graph: AnchorGraph, path: Array, in_zone: Dictionary[Vector2i, bool],
		separation: int) -> Array[Vector2i]:
	var reach := maxi(separation, 1)
	var best: Array[Vector2i] = []
	for k in path.size():
		var cell: Vector2i = path[k]
		if in_zone.has(cell):
			continue
		var heading: Vector2i = path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]
		var across := Vector2i(0, 1) if absi(heading.x) >= absi(heading.y) else Vector2i(1, 0)
		var section: Array[Vector2i] = [cell]
		for direction in [-1, 1]:
			for step in range(1, reach + 1):
				var next: Vector2i = cell + across * direction * step
				if not graph.has_anchor(next):
					break
				section.append(next)
		if best.is_empty() or section.size() < best.size():
			best = section
	best.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return best


# --- shape --------------------------------------------------------------------------------------

func _measure_shape(m: MapMetrics, ctx: MapGenContext, board: ProbeBoard) -> void:
	var grid := board.state.grid
	var total := grid.width * grid.height
	var open := 0
	var rough := 0
	var blocking := 0
	for cell in ctx.canvas.cells():
		var role := ctx.canvas.terrain_at(cell)
		if role == TerrainRole.OPEN:
			open += 1
		elif role == TerrainRole.ROUGH:
			rough += 1
		if not grid.is_passable(cell):
			blocking += 1
	m.open_pct = open * 100 / total
	m.rough_pct = rough * 100 / total
	m.blocking_pct = blocking * 100 / total
	var centre := grid.width / 2
	for y in grid.height:
		if grid.obstacle_height_at(Vector2i(centre, y)) > 0:
			continue
		var low := centre
		while low > 0 and grid.obstacle_height_at(Vector2i(low - 1, y)) == 0:
			low -= 1
		var high := centre
		while high < grid.width - 1 and grid.obstacle_height_at(Vector2i(high + 1, y)) == 0:
			high += 1
		m.max_sightline = maxi(m.max_sightline, high - low + 1)


# --- exposure -----------------------------------------------------------------------------------

## Percent of each zone's cells that the other zone can see (terrain only, height-1 line of sight). A line is
## symmetric, so each pair is traced once.
func _measure_exposure(m: MapMetrics, ctx: MapGenContext, board: ProbeBoard) -> void:
	var zone0: Array[Vector2i] = ctx.zones[0]
	var zone1: Array[Vector2i] = ctx.zones[1]
	var seen0 := PackedByteArray()
	seen0.resize(zone0.size())
	seen0.fill(0)
	var seen1 := PackedByteArray()
	seen1.resize(zone1.size())
	seen1.fill(0)
	for i in zone0.size():
		for j in zone1.size():
			if seen0[i] == 1 and seen1[j] == 1:
				continue
			if _sees(board.state, zone0[i], zone1[j]):
				seen0[i] = 1
				seen1[j] = 1
	m.exposure = [_percent(seen0), _percent(seen1)]


static func _percent(seen: PackedByteArray) -> int:
	if seen.is_empty():
		return 0
	var count := 0
	for v in seen:
		count += v
	return count * 100 / seen.size()


## Terrain line of sight between two cells, with LineOfSight's per-cell rule (the end cells never block; at an
## exact corner crossing the line is blocked only if both cells beside it block).
func _sees(state: BattleState, from: Vector2i, to: Vector2i) -> bool:
	var line := GridLine.trace(from, to)
	for i in range(1, line.cells.size() - 1):
		if LineOfSight.terrain_blocks(state, line.cells[i], EXPOSURE_THRESHOLD):
			return false
	for pair: Array in line.corners:
		if LineOfSight.terrain_blocks(state, pair[0], EXPOSURE_THRESHOLD) \
				and LineOfSight.terrain_blocks(state, pair[1], EXPOSURE_THRESHOLD):
			return false
	return true


# --- deployment capacity ------------------------------------------------------------------------

func _measure_capacity(m: MapMetrics, ctx: MapGenContext, board: ProbeBoard) -> void:
	var grid := board.state.grid
	var passable := func(cell: Vector2i) -> bool: return grid.is_passable(cell)
	for slot in 2:
		var zone: Array[Vector2i] = ctx.zones[slot]
		var open_cells := 0
		for cell in zone:
			if grid.is_passable(cell):
				open_cells += 1
		var needed := ctx.request.deploy_area[slot]
		m.zone_capacity_ok.append(open_cells * 100 >= CAPACITY_PERCENT * needed \
				and DeployPacker.fits(zone, passable, ctx.max_footprint()))
