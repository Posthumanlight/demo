extends GutTest


func _rows(w: int, h: int) -> Array:
	var rows := []
	for y in h:
		rows.append(".".repeat(w))
	return rows


func test_zoc_is_the_ring_around_a_hostile_2x2() -> void:
	var state := BattleBuilder.new().map(_rows(6, 6)) \
		.unit(1, Vector2i(0, 5)).unit(2, Vector2i(2, 2), 2).build()
	var zoc := ZoneOfControl.cells_for(state, 1)
	assert_eq(zoc.size(), 12)
	assert_true(zoc.has(Vector2i(1, 1)))
	assert_true(zoc.has(Vector2i(4, 4)))
	assert_false(zoc.has(Vector2i(2, 2)), "footprint itself is not ZoC")


func test_zoc_is_clipped_to_the_board() -> void:
	var state := BattleBuilder.new().map(_rows(4, 4)) \
		.unit(1, Vector2i(3, 3)).unit(2, Vector2i(0, 0)).build()
	assert_eq(ZoneOfControl.cells_for(state, 1).size(), 3)


func test_friendly_and_allied_units_project_no_zoc() -> void:
	var state := BattleBuilder.new().map(_rows(7, 3)) \
		.unit(1, Vector2i(0, 1)).unit(1, Vector2i(3, 1)).unit(2, Vector2i(6, 1)) \
		.alliance([1, 2]).build()
	assert_eq(ZoneOfControl.cells_for(state, 1).size(), 0)


func test_three_sides_each_see_only_hostile_zoc() -> void:
	var state := BattleBuilder.new().map(_rows(9, 3)) \
		.unit(1, Vector2i(0, 1)).unit(2, Vector2i(4, 1)).unit(3, Vector2i(8, 1)) \
		.alliance([1, 2]).build()
	var zoc_1 := ZoneOfControl.cells_for(state, 1)
	assert_true(zoc_1.has(Vector2i(7, 1)), "side 3 is hostile to side 1")
	assert_false(zoc_1.has(Vector2i(3, 1)), "side 2 is allied to side 1")
	var zoc_3 := ZoneOfControl.cells_for(state, 3)
	assert_true(zoc_3.has(Vector2i(1, 1)))
	assert_true(zoc_3.has(Vector2i(5, 1)))
