class_name RouteFinder
extends RefCounted
## Distinct routes between two cell sets (docs/design/procedural-battle-maps.md §6.2): iterative penalised
## shortest paths on an AnchorGraph.
## - Take the penalised-cheapest path (the first one has no penalties). After a route is accepted, every anchor
##   within `separation` of it (GridMath.distance, the game's tile distance) gets +PENALTY.
## - A later candidate is a new route only if at least half of its anchors are farther than `separation` from
##   every accepted route (i.e. carry no penalty yet), and its real (unpenalised) cost is within `slack_pct` %
##   of the first route's cost. The first candidate that fails either test ends the search.
## This is a generation heuristic on top of legality: anchors and step costs come from the graph (the real
## movement rules); only the penalties are its own.
## Determinism: sources row-major, MinHeap FIFO ties, steps in direction order; ties between equally cheap end
## anchors go to the one nearest the centre of the target anchors, then row-major (so on an open field the first
## route runs down the middle).

const PENALTY := 20
## Path limit when `max_routes` is 0 (no cap): a safety bound.
const UNCAPPED_LIMIT := 32


## The routes, each an Array[Vector2i] of anchors from a source anchor to a target anchor. It stops after
## max_routes + 1 routes (so a caller can see "too many"), at the first candidate that is not distinct or is
## outside the slack, or when no path exists. Sources and targets are the anchors whose footprint lies inside
## the given cells.
static func routes(graph: AnchorGraph, from_cells: Array[Vector2i], to_cells: Array[Vector2i],
		separation: int, slack_pct: int, max_routes: int) -> Array:
	var out: Array = []
	var sources := graph.anchors_inside(from_cells)
	var targets := graph.anchors_inside(to_cells)
	if sources.is_empty() or targets.is_empty():
		return out
	var n := graph.anchors().size()
	var penalty := PackedInt32Array()
	penalty.resize(n)
	penalty.fill(0)
	var target_mask := PackedByteArray()
	target_mask.resize(n)
	target_mask.fill(0)
	for anchor in targets:
		target_mask[graph.index_of(anchor)] = 1
	var limit := max_routes + 1 if max_routes > 0 else UNCAPPED_LIMIT
	var first_cost := -1
	while out.size() < limit:
		var found := _cheapest(graph, sources, targets, target_mask, penalty)
		if found.is_empty():
			break
		var path: PackedInt32Array = found[0]
		var plain_cost: int = found[1]
		if first_cost == -1:
			first_cost = plain_cost
		elif plain_cost * 100 > first_cost * (100 + slack_pct) or not _is_distinct(path, penalty):
			break
		var cells: Array[Vector2i] = []
		for i in path:
			cells.append(graph.anchors()[i])
		out.append(cells)
		penalty = _penalised(graph, cells, separation, penalty)
	return out


## At least half of the path's anchors carry no penalty, i.e. are farther than `separation` from every
## accepted route.
static func _is_distinct(path: PackedInt32Array, penalty: PackedInt32Array) -> bool:
	var free := 0
	for i in path:
		if penalty[i] == 0:
			free += 1
	return free * 2 >= path.size()


## Dijkstra from every source (starting at its own penalty) to the best target: [path as anchor indices,
## unpenalised cost], or [] if no target is reachable.
static func _cheapest(graph: AnchorGraph, sources: Array[Vector2i], targets: Array[Vector2i],
		target_mask: PackedByteArray, penalty: PackedInt32Array) -> Array:
	var anchors := graph.anchors()
	var offsets := graph.offsets()
	var adj := graph.targets()
	var step_costs := graph.step_costs()
	var n := anchors.size()
	var dist := PackedInt32Array()
	dist.resize(n)
	dist.fill(-1)
	var plain := PackedInt32Array()
	plain.resize(n)
	plain.fill(0)
	var parent := PackedInt32Array()
	parent.resize(n)
	parent.fill(-1)
	var frontier := MinHeap.new()
	for anchor in sources:
		var i := graph.index_of(anchor)
		dist[i] = penalty[i]
		frontier.push(dist[i], i)
	while not frontier.is_empty():
		var cost := frontier.peek_priority()
		var u: int = frontier.pop()
		if cost > dist[u]:
			continue
		for e in range(offsets[u], offsets[u + 1]):
			var v := adj[e]
			var total := cost + step_costs[e] + penalty[v]
			if dist[v] == -1 or total < dist[v]:
				dist[v] = total
				plain[v] = plain[u] + step_costs[e]
				parent[v] = u
				frontier.push(total, v)

	var best := _best_target(anchors, targets, target_mask, dist)
	if best == -1:
		return []
	var path := PackedInt32Array()
	var node := best
	while node != -1:
		path.append(node)
		node = parent[node]
	path.reverse()
	return [path, plain[best]]


## The reached target with the lowest cost; ties: nearest the targets' centre (squared distance, scaled by the
## target count to stay in integers), then row-major. -1 if none is reached.
static func _best_target(anchors: Array[Vector2i], targets: Array[Vector2i], target_mask: PackedByteArray,
		dist: PackedInt32Array) -> int:
	var m := targets.size()
	var sum := Vector2i.ZERO
	for anchor in targets:
		sum += anchor
	var best := -1
	var best_spread := 0
	for i in anchors.size():
		if target_mask[i] == 0 or dist[i] == -1:
			continue
		var offset := anchors[i] * m - sum
		var spread := offset.x * offset.x + offset.y * offset.y
		if best == -1 or dist[i] < dist[best] or (dist[i] == dist[best] and spread < best_spread):
			best = i
			best_spread = spread
	return best


## `penalty` plus PENALTY once for every anchor within `separation` (GridMath.distance) of any anchor of the
## path. The result is returned (and assigned by the caller) rather than relying on in-place mutation of a
## packed-array parameter.
static func _penalised(graph: AnchorGraph, path: Array[Vector2i], separation: int,
		penalty: PackedInt32Array) -> PackedInt32Array:
	var marked := PackedByteArray()
	marked.resize(penalty.size())
	marked.fill(0)
	for anchor in path:
		for dy in range(-separation, separation + 1):
			for dx in range(-separation, separation + 1):
				var offset := Vector2i(dx, dy)
				if GridMath.distance(offset) > separation:
					continue
				var i := graph.index_of(anchor + offset)
				if i != -1 and marked[i] == 0:
					marked[i] = 1
					penalty[i] += PENALTY
	return penalty
