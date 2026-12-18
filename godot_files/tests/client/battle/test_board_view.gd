extends GutTest


func test_forest_blocks_are_see_through() -> void:
	var grid := BattleBuilder.new().map(["..^.", ".W.."]).build().grid
	var board := BoardView.new()
	add_child_autofree(board)
	board.build(grid, TerrainPalette.new())
	var forest := board.get_node("Terrain_forest") as MultiMeshInstance3D
	var mat := forest.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
	assert_eq(mat.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA)
	assert_almost_eq(mat.albedo_color.a, 0.45, 0.001)
	assert_eq(mat.render_priority, BoardView.SEE_THROUGH_PRIORITY)
	assert_eq(forest.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var wall := board.get_node("Terrain_high_wall") as MultiMeshInstance3D
	assert_eq((wall.multimesh.mesh.surface_get_material(0) as StandardMaterial3D).transparency,
			BaseMaterial3D.TRANSPARENCY_DISABLED)


func test_see_through_keeps_the_palette_colour() -> void:
	var grid := BattleBuilder.new().map(["^"]).build().grid
	var palette := TerrainPalette.new()
	var board := BoardView.new()
	add_child_autofree(board)
	board.build(grid, palette)
	var forest := board.get_node("Terrain_forest") as MultiMeshInstance3D
	var mat := forest.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
	var want := palette.color_for(&"forest")
	assert_eq(Vector3(mat.albedo_color.r, mat.albedo_color.g, mat.albedo_color.b), Vector3(want.r, want.g, want.b))


func test_opaque_raised_blocks_still_cast_shadows() -> void:
	var grid := BattleBuilder.new().map(["W."]).build().grid
	var board := BoardView.new()
	add_child_autofree(board)
	board.build(grid, TerrainPalette.new())
	var wall := board.get_node("Terrain_high_wall") as MultiMeshInstance3D
	assert_eq(wall.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
