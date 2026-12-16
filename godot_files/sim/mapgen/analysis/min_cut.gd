class_name MinCut
extends RefCounted
## Minimum vertex cut between two anchor sets of an AnchorGraph (docs/design/procedural-battle-maps.md §6.2,
## "front width"): max-flow with unit vertex capacities. Each anchor is split into in → out (capacity 1;
## unlimited for source and sink anchors), each legal step is out → in (unlimited), and the flow runs from a
## super source to a super sink. By Menger's theorem the flow is the number of anchors that must be blocked to
## cut every source from every sink.
## The max-flow is Edmonds–Karp's shortest-augmenting-path method run in BFS phases (Dinic): each phase builds
## the BFS level graph once and saturates every shortest augmenting path in it, which needs a handful of BFS
## passes instead of one per unit of flow. The cut returned is the one nearest the sources (anchors whose in
## node the residual network reaches and whose out node it doesn't); it is the same for every maximum flow.
## Deterministic: nodes follow the graph's row-major anchor order, steps its direction order.

const INF := 1 << 30

# Residual network: arc e and its reverse e ^ 1; per-node adjacency as linked lists (_head / _next).
var _to := PackedInt32Array()
var _cap := PackedInt32Array()
var _next := PackedInt32Array()
var _head := PackedInt32Array()
var _level := PackedInt32Array()
var _iter := PackedInt32Array()
var _source := 0
var _sink := 0


## The cut anchors (cells for size 1), row-major; the front width is its size(). Empty when no sink is
## reachable from the sources (or either set has no anchor of the graph). Source and sink anchors are never cut;
## sets that overlap or are one step apart have no vertex cut, which is a caller error.
static func vertex_cut(graph: AnchorGraph, sources: Array[Vector2i], sinks: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var n := graph.anchors().size()
	var role := PackedByteArray()
	role.resize(n)
	role.fill(0)
	var any_source := false
	var any_sink := false
	for anchor in sources:
		var i := graph.index_of(anchor)
		if i != -1:
			role[i] = 1
			any_source = true
	for anchor in sinks:
		var i := graph.index_of(anchor)
		if i == -1:
			continue
		if role[i] == 1:
			push_error("MinCut: anchor %s is both a source and a sink" % anchor)
			return out
		role[i] = 2
		any_sink = true
	if not any_source or not any_sink:
		return out
	var flow: MinCut = new()
	flow._build(graph, role)
	if not flow._max_flow():
		push_error("MinCut: a source anchor is one step from a sink anchor; there is no vertex cut")
		return out
	flow._bfs_levels()
	var anchors := graph.anchors()
	for i in n:
		if flow._level[2 * i] != -1 and flow._level[2 * i + 1] == -1:
			out.append(anchors[i])
	return out


## Nodes: anchor i is in 2i / out 2i + 1; the super source and sink follow.
func _build(graph: AnchorGraph, role: PackedByteArray) -> void:
	var n := graph.anchors().size()
	var offsets := graph.offsets()
	var targets := graph.targets()
	_source = 2 * n
	_sink = 2 * n + 1
	_head.resize(2 * n + 2)
	_head.fill(-1)
	_level.resize(2 * n + 2)
	for i in n:
		_add_edge(2 * i, 2 * i + 1, 1 if role[i] == 0 else INF)
		for e in range(offsets[i], offsets[i + 1]):
			_add_edge(2 * i + 1, 2 * targets[e], INF)
		if role[i] == 1:
			_add_edge(_source, 2 * i, INF)
		elif role[i] == 2:
			_add_edge(2 * i + 1, _sink, INF)


## Adds from → to with `capacity` and its reverse to → from with 0 (arc ids e and e ^ 1).
func _add_edge(from: int, to: int, capacity: int) -> void:
	var e := _to.size()
	_to.append(to)
	_cap.append(capacity)
	_next.append(_head[from])
	_head[from] = e
	_to.append(from)
	_cap.append(0)
	_next.append(_head[to])
	_head[to] = e + 1


## Runs the flow to its maximum. False if an augmenting path has unlimited capacity (no finite cut).
func _max_flow() -> bool:
	while _bfs_levels():
		_iter = _head.duplicate()
		while true:
			var pushed := _augment()
			if pushed == -1:
				return false
			if pushed == 0:
				break
	return true


## BFS distances from the super source over arcs with residual capacity (-1 = not reached). True if the sink
## is reached.
func _bfs_levels() -> bool:
	_level.fill(-1)
	_level[_source] = 0
	var queue := PackedInt32Array([_source])
	var read := 0
	while read < queue.size():
		var u := queue[read]
		read += 1
		var e := _head[u]
		while e != -1:
			var v := _to[e]
			if _cap[e] > 0 and _level[v] == -1:
				_level[v] = _level[u] + 1
				queue.append(v)
			e = _next[e]
	return _level[_sink] != -1


## Finds one augmenting path in the level graph (iterative DFS, current-arc pointers in _iter) and pushes its
## bottleneck. Returns the amount pushed: 0 when the phase is blocked, -1 for an unlimited path.
func _augment() -> int:
	var path := PackedInt32Array()
	var u := _source
	while u != _sink:
		var advanced := false
		while _iter[u] != -1:
			var e := _iter[u]
			var v := _to[e]
			if _cap[e] > 0 and _level[v] == _level[u] + 1:
				path.append(e)
				u = v
				advanced = true
				break
			_iter[u] = _next[e]
		if advanced:
			continue
		if u == _source:
			return 0
		_level[u] = -1  # dead end for this phase
		var back := path[path.size() - 1]
		path.resize(path.size() - 1)
		u = _to[back ^ 1]
		_iter[u] = _next[_iter[u]]
	var bottleneck := INF
	for e in path:
		bottleneck = mini(bottleneck, _cap[e])
	if bottleneck >= INF:
		return -1
	for e in path:
		_cap[e] -= bottleneck
		_cap[e ^ 1] += bottleneck
	return bottleneck
