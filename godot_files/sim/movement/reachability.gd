class_name Reachability
extends RefCounted
## Result of Pathfinder.reachable: where a unit can get to this move, at what cost, by which path.
## Positions are anchors (top-left of the footprint).

const NO_ANCHOR := Vector2i(-1, -1)

var origin: Vector2i
var footprint_size: int
var _cost: Dictionary[Vector2i, int] = {}
var _parent: Dictionary[Vector2i, Vector2i] = {}
var _stoppable: Dictionary[Vector2i, bool] = {}


## Every source starts at cost 0 with no parent; `origin` is the first source.
func _init(p_sources: Array[Vector2i], p_size: int) -> void:
	origin = p_sources[0] if not p_sources.is_empty() else NO_ANCHOR
	footprint_size = p_size
	for source in p_sources:
		_cost[source] = 0


## True for a search source (a start anchor, not a move).
func is_source(anchor: Vector2i) -> bool:
	return _cost.get(anchor, -1) == 0 and not _parent.has(anchor)


## Records a (cheaper) way to reach `anchor` via `parent`. Used by Pathfinder.
func record(anchor: Vector2i, cost: int, parent: Vector2i) -> void:
	_cost[anchor] = cost
	_parent[anchor] = parent


func mark_stoppable(anchor: Vector2i) -> void:
	_stoppable[anchor] = true


func is_reachable(anchor: Vector2i) -> bool:
	return _cost.has(anchor)


## Cheapest cost to reach the anchor, or -1 if unreachable.
func cost_to(anchor: Vector2i) -> int:
	return _cost.get(anchor, -1)


## True if the unit can end its move here. The origin is never a stop (it is not a move).
func can_stop_at(anchor: Vector2i) -> bool:
	return _stoppable.has(anchor)


## Anchors stepped through to reach `anchor`, excluding the origin. Empty if unreachable or origin.
func path_to(anchor: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if is_source(anchor) or not is_reachable(anchor):
		return path
	var current := anchor
	while not is_source(current):
		path.append(current)
		current = _parent[current]
	path.reverse()
	return path


## All reachable anchors except the origin, in row-major order.
func reachable_anchors() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for anchor in _cost.keys():
		if not is_source(anchor):
			out.append(anchor)
	return _sorted(out)


func stoppable_anchors() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(_stoppable.keys())
	return _sorted(out)


## For a tapped cell, the cheapest stoppable anchor whose footprint covers it
## (ties: row-major anchor order), or NO_ANCHOR.
func best_stop_covering(cell: Vector2i) -> Vector2i:
	var best := NO_ANCHOR
	var best_cost := -1
	for dy in range(footprint_size - 1, -1, -1):
		for dx in range(footprint_size - 1, -1, -1):
			var anchor := cell - Vector2i(dx, dy)
			if not can_stop_at(anchor):
				continue
			var cost := cost_to(anchor)
			if best_cost == -1 or cost < best_cost:
				best = anchor
				best_cost = cost
	return best


static func _sorted(anchors: Array[Vector2i]) -> Array[Vector2i]:
	anchors.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return anchors
