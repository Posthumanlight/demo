extends GutTest


func test_forest_blocks_are_see_through() -> void:
	var grid := BattleBuilder.new().map(["..^.", ".W.."]).build().grid
	var board := BoardView.new()
	add_child_autofree(board)
	board.build(grid, TerrainPalette.new(), GroundStyle.new())
	var forest := board.get_node("Terrain_forest") as MultiMeshInstance3D
	var mat := forest.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
	assert_eq(mat.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA)
	assert_almost_eq(mat.albedo_color.a, 0.45, 0.001)
	assert_eq(mat.render_priority, RenderOrder.SEE_THROUGH, "after the overlay, depth-sorted with VFX")
	assert_eq(forest.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var wall := board.get_node("Terrain_high_wall") as MultiMeshInstance3D
	assert_eq((wall.multimesh.mesh.surface_get_material(0) as StandardMaterial3D).transparency,
			BaseMaterial3D.TRANSPARENCY_DISABLED)


func test_see_through_keeps_the_palette_colour() -> void:
	var grid := BattleBuilder.new().map(["^"]).build().grid
	var palette := TerrainPalette.new()
	var board := BoardView.new()
	add_child_autofree(board)
	board.build(grid, palette, GroundStyle.new())
	var forest := board.get_node("Terrain_forest") as MultiMeshInstance3D
	var mat := forest.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
	var want := palette.color_for(&"forest")
	assert_eq(Vector3(mat.albedo_color.r, mat.albedo_color.g, mat.albedo_color.b), Vector3(want.r, want.g, want.b))


func test_opaque_raised_blocks_still_cast_shadows() -> void:
	var grid := BattleBuilder.new().map(["W."]).build().grid
	var board := BoardView.new()
	add_child_autofree(board)
	board.build(grid, TerrainPalette.new(), GroundStyle.new())
	var wall := board.get_node("Terrain_high_wall") as MultiMeshInstance3D
	assert_eq(wall.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


func test_board_view_builds_blocks_for_raised_terrain_only() -> void:
	var grid := BattleBuilder.new().map(["..^.", ".W.~"]).build().grid
	var board := BoardView.new()
	add_child_autofree(board)
	board.build(grid, TerrainPalette.new(), GroundStyle.new())
	assert_not_null(board.get_node_or_null("GroundView"))
	assert_null(board.get_node_or_null("Terrain_open"))
	assert_null(board.get_node_or_null("Terrain_water"))
	assert_not_null(board.get_node_or_null("Terrain_forest"))
	assert_not_null(board.get_node_or_null("Terrain_high_wall"))
	assert_eq(board.get_child_count(), 3, "ground + one block layer per raised terrain type")
	assert_eq(board.ground().board_cells, Vector2i(4, 2))
