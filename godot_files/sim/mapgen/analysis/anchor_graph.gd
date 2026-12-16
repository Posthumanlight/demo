class_name AnchorGraph
extends RefCounted
## The anchor graph G_s of one footprint size (docs/design/procedural-battle-maps.md §6): the anchors where an
## s×s ground probe may stand, joined by its legal steps with their costs. Built only from the real movement
## rules (the pathfinder's rule set for the probe), so it never disagrees with a move order: anchors are the
## positions the rules let the probe stop at (`can_stop`), and steps and their costs come from
## `MovementRuleSet.cost_of_step`, evaluated once per (anchor, direction) when the graph is first used and then
## cached. Every search (costs_from, MinCut, RouteFinder) runs on the cached lists.
## `ends_movement` is not applied: the probe board is empty and nothing ends a move on an empty board today
## (zone of control needs units). Revisit if a rule that ends movement without units is ever added.
## Determinism: anchors are row-major, each anchor's neighbours in GridMath.DIRECTIONS order.

var board: ProbeBoard
var unit_size: int
var probe: BattleUnit
var _rules: MovementRuleSet
var _ctx: MoveContext
var _built := false
var _anchors: Array[Vector2i] = []
var _index: Dictionary[Vector2i, int] = {}
# Compressed adjacency: anchor i's steps are entries _offsets[i] .. _offsets[i + 1] - 1 of _adj / _cost.
var _offsets := PackedInt32Array()
var _adj := PackedInt32Array()
var _cost := PackedInt32Array()


func _init(p_board: ProbeBoard, p_size: int, pathfinder: Pathfinder) -> void:
	board = p_board
	unit_size = p_size
	probe = board.probe(unit_size)
	_rules = pathfinder.rules_for(probe)
	_ctx = MoveContext.new(board.state, probe)


## Every anchor where the probe can stand, row-major. Shared: don't modify.
func anchors() -> Array[Vector2i]:
	_build()
	return _anchors


## The anchor's position in anchors(), or -1 if the probe can't stand there.
func index_of(anchor: Vector2i) -> int:
	_build()
	return _index.get(anchor, -1)


func has_anchor(anchor: Vector2i) -> bool:
	return index_of(anchor) != -1


## The anchors one legal step from `anchor`, as [Vector2i, step cost] pairs in GridMath.DIRECTIONS order.
## Empty for a cell that is not an anchor.
func neighbours(anchor: Vector2i) -> Array:
	var out: Array = []
	var i := index_of(anchor)
	if i == -1:
		return out
	for e in range(_offsets[i], _offsets[i + 1]):
		out.append([_anchors[_adj[e]], _cost[e]])
	return out


## Index form of the adjacency for the searches: anchor i's steps are entries offsets[i] .. offsets[i + 1] - 1
## of targets() (anchor indices) and step_costs(). Read-only.
func offsets() -> PackedInt32Array:
	_build()
	return _offsets


func targets() -> PackedInt32Array:
	_build()
	return _adj


func step_costs() -> PackedInt32Array:
	_build()
	return _cost


## The anchors whose whole footprint lies inside `cells`, row-major.
func anchors_inside(cells: Array[Vector2i]) -> Array[Vector2i]:
	var cell_set: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		cell_set[cell] = true
	var out: Array[Vector2i] = []
	for anchor in anchors():
		var inside := true
		for cell in Footprint.cells(anchor, unit_size):
			if not cell_set.has(cell):
				inside = false
				break
		if inside:
			out.append(anchor)
	return out


## Cheapest movement cost from the anchors inside `cells` (cost 0) to every reachable anchor, keys row-major.
## A multi-source Dijkstra over the cached steps (the same costs Pathfinder.search finds on the empty board).
func costs_from(cells: Array[Vector2i]) -> Dictionary[Vector2i, int]:
	var dist := cost_indices(anchors_inside(cells))
	var out: Dictionary[Vector2i, int] = {}
	for i in dist.size():
		if dist[i] != -1:
			out[_anchors[i]] = dist[i]
	return out


## costs_from by anchor index: cost per anchor index from the given source anchors, -1 if unreachable.
func cost_indices(sources: Array[Vector2i]) -> PackedInt32Array:
	_build()
	var dist := PackedInt32Array()
	dist.resize(_anchors.size())
	dist.fill(-1)
	var frontier := MinHeap.new()
	for anchor in sources:
		var s: int = _index.get(anchor, -1)
		if s != -1 and dist[s] != 0:
			dist[s] = 0
			frontier.push(0, s)
	while not frontier.is_empty():
		var cost := frontier.peek_priority()
		var u: int = frontier.pop()
		if cost > dist[u]:
			continue
		for e in range(_offsets[u], _offsets[u + 1]):
			var v := _adj[e]
			var total := cost + _cost[e]
			if dist[v] == -1 or total < dist[v]:
				dist[v] = total
				frontier.push(total, v)
	return dist


func _build() -> void:
	if _built:
		return
	_built = true
	if _rules == null:
		_offsets.append(0)
		return
	var grid := board.state.grid
	for y in grid.height:
		for x in grid.width:
			var anchor := Vector2i(x, y)
			if _rules.can_stop(_ctx, anchor):
				_index[anchor] = _anchors.size()
				_anchors.append(anchor)
	_offsets.resize(_anchors.size() + 1)
	for i in _anchors.size():
		_offsets[i] = _adj.size()
		var anchor := _anchors[i]
		for dir in GridMath.DIRECTIONS:
			var next := anchor + dir
			var j: int = _index.get(next, -1)
			if j == -1:
				continue
			var step := _rules.cost_of_step(_ctx, anchor, next)
			if step != MovementRule.BLOCKED:
				_adj.append(j)
				_cost.append(step)
	_offsets[_anchors.size()] = _adj.size()
