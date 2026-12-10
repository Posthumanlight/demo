extends GutTest
## Supercover lines for line of sight (docs/design/attacks-and-damage.md §3.2).


func _sorted(cells: Array[Vector2i]) -> Array[Vector2i]:
	var out := cells.duplicate()
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


func test_single_cell() -> void:
	var t := GridLine.trace(Vector2i(2, 2), Vector2i(2, 2))
	assert_eq(t.cells, [Vector2i(2, 2)])
	assert_eq(t.corners.size(), 0)


func test_horizontal_line_includes_endpoints() -> void:
	var t := GridLine.trace(Vector2i(0, 1), Vector2i(4, 1))
	assert_eq(t.cells, [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)])
	assert_eq(t.corners.size(), 0)


func test_vertical_line_going_up() -> void:
	var t := GridLine.trace(Vector2i(1, 3), Vector2i(1, 0))
	assert_eq(t.cells, [Vector2i(1, 3), Vector2i(1, 2), Vector2i(1, 1), Vector2i(1, 0)])


func test_exact_diagonal_crosses_corners() -> void:
	var t := GridLine.trace(Vector2i(0, 0), Vector2i(2, 2))
	assert_eq(t.cells, [Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 2)])
	assert_eq(t.corners, [[Vector2i(1, 0), Vector2i(0, 1)], [Vector2i(2, 1), Vector2i(1, 2)]])


func test_shallow_line_crosses_every_touched_cell() -> void:
	# Centre (0.5, 0.5) to (3.5, 1.5): halfway, the line is at (2, 1), a cell corner.
	var t := GridLine.trace(Vector2i(0, 0), Vector2i(3, 1))
	assert_eq(t.cells, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 1), Vector2i(3, 1)])
	assert_eq(t.corners, [[Vector2i(2, 0), Vector2i(1, 1)]])


func test_steep_line_through_a_corner() -> void:
	# Centre (0.5, 0.5) to (1.5, 3.5): halfway, the line is at (1, 2), a cell corner.
	var t := GridLine.trace(Vector2i(0, 0), Vector2i(1, 3))
	assert_eq(t.cells, [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 2), Vector2i(1, 3)])
	assert_eq(t.corners, [[Vector2i(1, 1), Vector2i(0, 2)]])


func test_line_without_corners_steps_one_axis_at_a_time() -> void:
	# Centre (0.5, 0.5) to (2.5, 1.5): crosses x = 1 at y = 0.75 and y = 1 at x = 1.5.
	var t := GridLine.trace(Vector2i(0, 0), Vector2i(2, 1))
	assert_eq(t.cells, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)])
	assert_eq(t.corners.size(), 0)


func test_reverse_trace_covers_the_same_cells() -> void:
	var pairs := [[Vector2i(0, 0), Vector2i(5, 2)], [Vector2i(1, 4), Vector2i(6, 0)], [Vector2i(0, 0), Vector2i(3, 3)]]
	for pair: Array in pairs:
		var forward := GridLine.trace(pair[0], pair[1])
		var backward := GridLine.trace(pair[1], pair[0])
		assert_eq(_sorted(forward.cells), _sorted(backward.cells), "cells for %s" % [pair])
		assert_eq(forward.corners.size(), backward.corners.size(), "corners for %s" % [pair])
