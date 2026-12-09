extends GutTest


func test_valid_passable_terrain_has_no_errors() -> void:
	assert_eq(TerrainDef.create(&"open", true, 1, 0).validate().size(), 0)


func test_valid_obstacle_with_height_has_no_errors() -> void:
	assert_eq(TerrainDef.create(&"high_wall", false, 1, 2).validate().size(), 0)


func test_passable_terrain_with_height_is_rejected() -> void:
	var errors := TerrainDef.create(&"hill", true, 1, 1).validate()
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "height 0")


func test_multiplier_below_one_is_rejected() -> void:
	assert_eq(TerrainDef.create(&"bad", true, 0, 0).validate().size(), 1)


func test_empty_id_is_rejected() -> void:
	assert_eq(TerrainDef.create(&"", true, 1, 0).validate().size(), 1)
