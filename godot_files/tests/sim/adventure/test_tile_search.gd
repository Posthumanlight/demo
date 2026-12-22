extends GutTest
## The adventure map's one shortest-path search: step cost = GridMath step (2 / 3) x the entered tile's cost.


func _uniform(size: Vector2i, cost: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(size.x * size.y)
	out.fill(cost)
	return out


func test_strip_costs() -> void:
	var field := TileSearch.run(Vector2i(5, 1), _uniform(Vector2i(5, 1), 2), PackedInt32Array([0]))
	assert_eq(field.cost_at(Vector2i(0, 0)), 0)
	assert_eq(field.cost_at(Vector2i(4, 0)), 16)


func test_diagonal_uses_three() -> void:
	var field := TileSearch.run(Vector2i(2, 2), _uniform(Vector2i(2, 2), 2), PackedInt32Array([0]))
	assert_eq(field.cost_at(Vector2i(1, 1)), 6)


func test_blocked_tiles_are_not_entered_but_may_be_sources() -> void:
	var cost := PackedInt32Array([0, 1, 0, 1])
	var field := TileSearch.run(Vector2i(4, 1), cost, PackedInt32Array([0]))
	assert_eq(field.cost_at(Vector2i(1, 0)), 2)
	assert_eq(field.cost_at(Vector2i(2, 0)), TileField.UNREACHED)
	assert_eq(field.cost_at(Vector2i(3, 0)), TileField.UNREACHED)
	assert_eq(field.path_to(Vector2i(3, 0)), [] as Array[Vector2i])


func test_path_runs_from_source_to_cell() -> void:
	# A wall with a gap at the bottom.
	var cost := PackedInt32Array([
		1, 0, 1,
		1, 0, 1,
		1, 1, 1])
	var field := TileSearch.run(Vector2i(3, 3), cost, PackedInt32Array([0]))
	assert_eq(field.path_to(Vector2i(2, 0)), [
		Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, 0)] as Array[Vector2i])
	assert_eq(field.cost_at(Vector2i(2, 0)), 10)


func test_nearest_source_wins_ties_by_order() -> void:
	var field := TileSearch.run(Vector2i(3, 1), _uniform(Vector2i(3, 1), 1), PackedInt32Array([0, 2]))
	assert_eq(field.source[1], 0)
	assert_eq(field.source[2], 1)


func test_matches_heap_dijkstra_on_random_grids() -> void:
	var size := Vector2i(20, 20)
	var random := MapGenRandom.new(5, 0)
	for grid in 20:
		var cost := PackedInt32Array()
		for i in size.x * size.y:
			cost.append(random.roll(0, 4))
		var sources := PackedInt32Array([random.roll(0, 399), random.roll(0, 399)])
		assert_eq(TileSearch.run(size, cost, sources).cost, _reference(size, cost, sources), "grid %d" % grid)


## Textbook Dijkstra over MinHeap, to compare the bucket queue against.
func _reference(size: Vector2i, enter: PackedInt32Array, sources: PackedInt32Array) -> PackedInt32Array:
	var best := PackedInt32Array()
	best.resize(enter.size())
	best.fill(-1)
	var heap := MinHeap.new()
	for s in sources:
		best[s] = 0
		heap.push(0, s)
	while not heap.is_empty():
		var at := heap.peek_priority()
		var tile: int = heap.pop()
		if best[tile] != at:
			continue
		var cell := Vector2i(tile % size.x, tile / size.x)
		for dir in GridMath.DIRECTIONS:
			var to := cell + dir
			if to.x < 0 or to.y < 0 or to.x >= size.x or to.y >= size.y:
				continue
			var j := to.y * size.x + to.x
			if enter[j] == 0:
				continue
			var next := at + GridMath.step_base_cost(dir) * enter[j]
			if best[j] == -1 or next < best[j]:
				best[j] = next
				heap.push(next, j)
	return best
