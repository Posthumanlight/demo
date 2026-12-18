extends GutTest


func _cells(list: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in list:
		out.append(c)
	return out


func test_set_cells_sets_only_that_bit() -> void:
	var g := HighlightGrid.new(Vector2i(4, 3), 4)
	g.set_cells(2, _cells([Vector2i(1, 1)]))
	assert_eq(g.bits_at(Vector2i(1, 1)), 4)
	assert_eq(g.bits_at(Vector2i(0, 0)), 0)


func test_set_cells_replaces_the_layer() -> void:
	var g := HighlightGrid.new(Vector2i(4, 3), 4)
	g.set_cells(1, _cells([Vector2i(0, 0)]))
	g.set_cells(0, _cells([Vector2i(0, 0)]))
	g.set_cells(1, _cells([Vector2i(2, 2)]))
	assert_eq(g.bits_at(Vector2i(0, 0)), 1)
	assert_eq(g.cells_in(1), _cells([Vector2i(2, 2)]))


func test_out_of_bounds_cells_are_ignored() -> void:
	var g := HighlightGrid.new(Vector2i(2, 2), 2)
	g.set_cells(0, _cells([Vector2i(-1, 0), Vector2i(2, 0), Vector2i(0, 5), Vector2i(1, 1)]))
	assert_eq(g.cells_in(0), _cells([Vector2i(1, 1)]))
	assert_eq(g.bits_at(Vector2i(9, 9)), 0)
	assert_eq(g.key_at(Vector2i(-1, -1)), 0)


func test_cells_in_is_sorted_by_y_then_x() -> void:
	var g := HighlightGrid.new(Vector2i(4, 4), 1)
	g.set_cells(0, _cells([Vector2i(3, 2), Vector2i(0, 2), Vector2i(2, 0)]))
	assert_eq(g.cells_in(0), _cells([Vector2i(2, 0), Vector2i(0, 2), Vector2i(3, 2)]))


func test_layer_8_goes_to_green() -> void:
	var g := HighlightGrid.new(Vector2i(2, 2), 10)
	g.set_cells(8, _cells([Vector2i(0, 0)]))
	assert_eq(g.bits_at(Vector2i(0, 0)), 256)
	var px := g.to_image().get_pixel(0, 0)
	assert_eq(px.r8, 0)
	assert_eq(px.g8, 1)


func test_footprint_writes_key_on_every_covered_cell() -> void:
	var g := HighlightGrid.new(Vector2i(5, 5), 3)
	var rect := HighlightGrid.footprint_rect(Vector2i(1, 1), 2)
	g.set_footprints(1, [rect] as Array[Rect2i])
	var key := HighlightGrid.footprint_key(Vector2i(1, 1))
	for c in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]:
		assert_eq(g.key_at(c), key)
		assert_eq(g.bits_at(c), 2)
	assert_eq(g.key_at(Vector2i(3, 3)), 0)
	assert_eq(g.cells_in(1).size(), 4)


func test_footprint_clipped_to_the_board() -> void:
	var g := HighlightGrid.new(Vector2i(2, 2), 2)
	g.set_footprints(0, [Rect2i(1, 1, 2, 2)] as Array[Rect2i])
	assert_eq(g.cells_in(0), _cells([Vector2i(1, 1)]))


func test_clear_drops_one_layer() -> void:
	var g := HighlightGrid.new(Vector2i(3, 3), 3)
	g.set_cells(0, _cells([Vector2i(0, 0)]))
	g.set_cells(1, _cells([Vector2i(0, 0)]))
	g.clear(0)
	assert_eq(g.bits_at(Vector2i(0, 0)), 2)


func test_clear_all_drops_cells_and_keys() -> void:
	var g := HighlightGrid.new(Vector2i(3, 3), 3)
	g.set_footprints(2, [HighlightGrid.footprint_rect(Vector2i(1, 1), 1)] as Array[Rect2i])
	g.clear_all()
	assert_eq(g.bits_at(Vector2i(1, 1)), 0)
	assert_eq(g.key_at(Vector2i(1, 1)), 0)
	assert_true(g.cells_in(2).is_empty())


func test_invalid_layer_is_a_no_op() -> void:
	var g := HighlightGrid.new(Vector2i(2, 2), 2)
	g.set_cells(5, _cells([Vector2i(0, 0)]))
	g.clear(-1)
	assert_push_error_count(2)
	assert_eq(g.bits_at(Vector2i(0, 0)), 0)


func test_adjacent_footprints_never_share_a_key() -> void:
	for dx in range(-3, 4):
		for dy in range(-3, 4):
			if dx == 0 and dy == 0:
				continue
			for base in [Vector2i(0, 0), Vector2i(17, 9), Vector2i(36, 36)]:
				assert_ne(HighlightGrid.footprint_key(base), HighlightGrid.footprint_key(base + Vector2i(dx, dy)))


func test_key_is_never_zero() -> void:
	for x in range(0, 64):
		for y in range(0, 64):
			var k := HighlightGrid.footprint_key(Vector2i(x, y))
			assert_true(k >= 1 and k <= 255)


func test_to_image_encodes_channels() -> void:
	var g := HighlightGrid.new(Vector2i(3, 2), 12)
	g.set_cells(1, [Vector2i(2, 1)] as Array[Vector2i])
	g.set_footprints(9, [HighlightGrid.footprint_rect(Vector2i(2, 1), 1)] as Array[Rect2i])
	var img := g.to_image()
	assert_eq(img.get_size(), Vector2i(3, 2))
	assert_eq(img.get_format(), Image.FORMAT_RGBA8)
	var px := img.get_pixel(2, 1)
	assert_eq(px.r8, 2)
	assert_eq(px.g8, 2)
	assert_eq(px.b8, HighlightGrid.footprint_key(Vector2i(2, 1)))
	assert_eq(px.a8, 0)
