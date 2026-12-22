class_name TileSearch
extends RefCounted
## The adventure map's one shortest-path search (roads, reachability, travel costs): multi-source Dijkstra over flat
## arrays. A step costs GridMath's 2 (orthogonal) or 3 (diagonal) times the entered tile's cost; diagonal steps between
## two blocked tiles are allowed (adventure-map.md §2).
##
## Costs are small integers, so the frontier is a ring of buckets instead of a heap (a 128x128 map has 16,384 tiles).
## Tiles of equal cost are taken in the order they were found, which makes ties deterministic.

const BLOCKED := 0


## `enter_cost`: per tile (row-major) the cost factor of entering it, BLOCKED (0) = can't be entered. `sources`: tile
## indices with cost 0; a source may itself be blocked.
static func run(size: Vector2i, enter_cost: PackedInt32Array, sources: PackedInt32Array) -> TileField:
	var field := TileField.new(size)
	var best := field.cost
	var source := field.source
	var parent := field.parent
	var highest := 1
	for c in enter_cost:
		highest = maxi(highest, c)
	var ring := highest * GridMath.DIAG_COST + 1
	var buckets: Array[PackedInt32Array] = []
	for i in ring:
		buckets.append(PackedInt32Array())
	var waiting := 0
	for i in sources.size():
		if best[sources[i]] == TileField.UNREACHED:
			best[sources[i]] = 0
			source[sources[i]] = i
			buckets[0].append(sources[i])
			waiting += 1
	var step_x := PackedInt32Array()
	var step_y := PackedInt32Array()
	var step_cost := PackedInt32Array()
	for dir in GridMath.DIRECTIONS:
		step_x.append(dir.x)
		step_y.append(dir.y)
		step_cost.append(GridMath.step_base_cost(dir))
	var width := size.x
	var height := size.y
	var at := 0
	while waiting > 0:
		# No step is free, so nothing is added to the bucket being emptied.
		var bucket := buckets[at % ring]
		buckets[at % ring] = PackedInt32Array()
		waiting -= bucket.size()
		for tile in bucket:
			if best[tile] != at:
				continue  # a cheaper way was found after it was queued
			var x := tile % width
			var y := tile / width
			for d in 8:
				var nx := x + step_x[d]
				var ny := y + step_y[d]
				if nx < 0 or ny < 0 or nx >= width or ny >= height:
					continue
				var next := ny * width + nx
				var factor := enter_cost[next]
				if factor == BLOCKED:
					continue
				var total := at + step_cost[d] * factor
				if best[next] == TileField.UNREACHED or total < best[next]:
					best[next] = total
					source[next] = source[tile]
					parent[next] = tile
					buckets[total % ring].append(next)
					waiting += 1
		at += 1
	field.cost = best
	field.source = source
	field.parent = parent
	return field
