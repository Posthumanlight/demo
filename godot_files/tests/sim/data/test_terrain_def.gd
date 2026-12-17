extends GutTest

const Sight = TerrainDef.Sight


func test_valid_passable_terrain_has_no_errors() -> void:
	assert_eq(TerrainDef.create(&"open", true, 1).validate().size(), 0)


func test_valid_blocking_obstacle_has_no_errors() -> void:
	assert_eq(TerrainDef.create(&"high_wall", false, 1, Sight.BLOCKS).validate().size(), 0)


func test_valid_concealing_passable_terrain_has_no_errors() -> void:
	assert_eq(TerrainDef.create(&"forest", true, 1, Sight.CONCEALS).validate().size(), 0)


func test_sight_defaults_to_clear() -> void:
	assert_eq(TerrainDef.create(&"open", true).sight, Sight.CLEAR)


func test_passable_blocking_terrain_is_rejected() -> void:
	var errors := TerrainDef.create(&"hedge", true, 1, Sight.BLOCKS).validate()
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "blocking terrain must be impassable")


func test_impassable_concealing_terrain_is_rejected() -> void:
	var errors := TerrainDef.create(&"thicket", false, 1, Sight.CONCEALS).validate()
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "concealing terrain must be passable")


func test_multiplier_below_one_is_rejected() -> void:
	assert_eq(TerrainDef.create(&"bad", true, 0).validate().size(), 1)


func test_empty_id_is_rejected() -> void:
	assert_eq(TerrainDef.create(&"", true, 1).validate().size(), 1)
