extends GutTest

var open := TerrainDef.create(&"open", true, 1)


func _map(w: int, h: int, cells: PackedByteArray, palette: Array[TerrainDef]) -> BattleMapDef:
	return BattleMapDef.create(w, h, palette, cells)


func test_valid_map_has_no_errors() -> void:
	var m := _map(2, 1, PackedByteArray([0, 0]), [open])
	assert_eq(m.validate().size(), 0)


func test_cell_count_mismatch_is_rejected() -> void:
	var m := _map(2, 2, PackedByteArray([0, 0, 0]), [open])
	assert_gt(m.validate().size(), 0)


func test_palette_index_out_of_range_is_rejected() -> void:
	var m := _map(2, 1, PackedByteArray([0, 1]), [open])
	assert_gt(m.validate().size(), 0)


func test_zero_size_is_rejected() -> void:
	var m := _map(0, 1, PackedByteArray(), [open])
	assert_gt(m.validate().size(), 0)


func test_invalid_terrain_type_errors_are_included() -> void:
	var hedge := TerrainDef.create(&"hedge", true, 1, TerrainDef.Sight.BLOCKS)
	var m := _map(1, 1, PackedByteArray([0]), [hedge])
	assert_gt(m.validate().size(), 0)


func test_terrain_index_is_row_major() -> void:
	var rough := TerrainDef.create(&"rough", true, 2)
	var m := _map(2, 2, PackedByteArray([0, 0, 0, 1]), [open, rough])
	assert_eq(m.terrain_at(Vector2i(1, 1)), rough)
	assert_eq(m.terrain_at(Vector2i(1, 0)), open)
