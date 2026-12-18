extends GutTest


func test_cells_of_1x1_is_the_anchor() -> void:
	assert_eq(Footprint.cells(Vector2i(3, 4), 1), [Vector2i(3, 4)])


func test_cells_of_2x2_are_row_major_from_anchor() -> void:
	assert_eq(Footprint.cells(Vector2i(1, 1), 2),
		[Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)])


func test_cells_of_3x3_has_nine_cells() -> void:
	assert_eq(Footprint.cells(Vector2i.ZERO, 3).size(), 9)


func test_contains() -> void:
	assert_true(Footprint.contains(Vector2i(1, 1), 2, Vector2i(2, 2)))
	assert_false(Footprint.contains(Vector2i(1, 1), 2, Vector2i(3, 2)))
	assert_false(Footprint.contains(Vector2i(1, 1), 2, Vector2i(0, 1)))


func test_entered_cells_orthogonal_2x2_is_the_leading_edge() -> void:
	assert_eq(Footprint.entered_cells(Vector2i(0, 0), Vector2i(1, 0), 2),
		[Vector2i(2, 0), Vector2i(2, 1)])


func test_entered_cells_diagonal_2x2_is_the_l_shaped_band() -> void:
	assert_eq(Footprint.entered_cells(Vector2i(0, 0), Vector2i(1, 1), 2),
		[Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)])


func test_entered_cells_1x1_is_the_destination() -> void:
	assert_eq(Footprint.entered_cells(Vector2i(0, 0), Vector2i(1, 1), 1), [Vector2i(1, 1)])


func test_ring_of_1x1_has_8_cells_around_it() -> void:
	var ring := Footprint.ring(Vector2i(5, 5), 1)
	assert_eq(ring.size(), 8)
	assert_false(ring.has(Vector2i(5, 5)))
	assert_true(ring.has(Vector2i(4, 4)))
	assert_true(ring.has(Vector2i(6, 6)))


func test_ring_of_2x2_has_12_cells() -> void:
	assert_eq(Footprint.ring(Vector2i(5, 5), 2).size(), 12)


func test_ring_of_3x3_has_16_cells() -> void:
	assert_eq(Footprint.ring(Vector2i(5, 5), 3).size(), 16)


func test_corner_anchors_of_a_diagonal_step() -> void:
	assert_eq(Footprint.corner_anchors(Vector2i(2, 2), Vector2i(1, -1)),
		[Vector2i(3, 2), Vector2i(2, 1)])


func test_distance_between_1x1_neighbours_is_1() -> void:
	assert_eq(Footprint.distance(Vector2i(2, 2), 1, Vector2i(3, 2), 1), 1)
	assert_eq(Footprint.distance(Vector2i(2, 2), 1, Vector2i(3, 3), 1), 1)
	assert_eq(Footprint.distance(Vector2i(2, 2), 1, Vector2i(1, 1), 1), 1)


func test_distance_between_1x1_cells_uses_cell_distance() -> void:
	assert_eq(Footprint.distance(Vector2i(0, 0), 1, Vector2i(4, 3), 1), 5)


func test_distance_from_2x2_measures_from_the_nearest_cell() -> void:
	# 2x2 at (0,0) covers x 0..1; a 1x1 at (3,1) is 2 columns from x=1.
	assert_eq(Footprint.distance(Vector2i(0, 0), 2, Vector2i(3, 1), 1), 2)
	assert_eq(Footprint.distance(Vector2i(0, 0), 2, Vector2i(2, 2), 1), 1)


func test_distance_between_3x3_footprints() -> void:
	# Gap of (2, 2) between the nearest corners: 2 + 1.
	assert_eq(Footprint.distance(Vector2i(0, 0), 3, Vector2i(4, 4), 3), 3)


func test_overlapping_footprints_have_distance_0() -> void:
	assert_eq(Footprint.distance(Vector2i(0, 0), 2, Vector2i(1, 1), 1), 0)


func test_distance_is_symmetric() -> void:
	assert_eq(Footprint.distance(Vector2i(0, 0), 2, Vector2i(5, 3), 3),
		Footprint.distance(Vector2i(5, 3), 3, Vector2i(0, 0), 2))

func test_union_dedups_overlapping_footprints() -> void:
	var anchors: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0)]
	var cells := Footprint.union(anchors, 2)
	assert_eq(cells.size(), 6)
	assert_eq(cells, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 0), Vector2i(2, 1)])


func test_union_skips_excluded() -> void:
	var anchors: Array[Vector2i] = [Vector2i(0, 0)]
	var exclude: Array[Vector2i] = [Vector2i(1, 1)]
	assert_eq(Footprint.union(anchors, 2, exclude), [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)])
