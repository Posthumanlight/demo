extends GutTest


func _build(map: Array, style: GroundStyle = null) -> GroundView:
	var grid := BattleBuilder.new().map(map).build().grid
	var ground := GroundView.new()
	add_child_autofree(ground)
	ground.build(grid, TerrainPalette.new(), style if style else GroundStyle.new())
	return ground


func test_ground_plane_covers_ground_rect() -> void:
	var style := GroundStyle.new()
	style.apron_cells = 5
	var grid := BattleBuilder.new().map(["....", "...."]).build().grid
	var ground := _build(["....", "...."], style)
	var want := BoardCoords.ground_rect(grid, 5)
	var plane := ground.get_node("Plane") as MeshInstance3D
	var box := plane.get_aabb()
	assert_almost_eq(box.position.x, want.position.x, 0.0001)
	assert_almost_eq(box.position.z, want.position.y, 0.0001)
	assert_almost_eq(box.size.x, want.size.x, 0.0001)
	assert_almost_eq(box.size.z, want.size.y, 0.0001)
	assert_almost_eq(box.position.y, 0.0, 0.0001, "the ground lies at y = 0")
	assert_almost_eq(box.size.y, 0.0, 0.0001)


func test_ground_material_contract() -> void:
	var ground := _build(["..~", "..."])
	var plane := ground.get_node("Plane") as MeshInstance3D
	var material := plane.material_override as ShaderMaterial
	assert_not_null(material)
	assert_eq(material.get_shader_parameter("board_cells"), Vector2i(3, 2))
	assert_almost_eq(float(material.get_shader_parameter("cell_size")), BoardCoords.CELL_SIZE, 0.0001)
	var apron := material.get_shader_parameter("apron_color") as Color
	var want := TerrainPalette.new().color_for(&"open")
	assert_almost_eq(apron.r, want.r, 0.0001)
	assert_almost_eq(apron.g, want.g, 0.0001)
	assert_almost_eq(apron.b, want.b, 0.0001)
	assert_not_null(material.get_shader_parameter("terrain_map") as Texture2D)
	assert_eq(plane.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(ground.board_cells, Vector2i(3, 2))


func test_rebuild_replaces_the_plane() -> void:
	var ground := _build(["...."])
	var grid := BattleBuilder.new().map(["..", "..", ".."]).build().grid
	ground.build(grid, TerrainPalette.new(), GroundStyle.new())
	await wait_process_frames(1)
	assert_eq(ground.get_child_count(), 1)
	assert_eq(ground.board_cells, Vector2i(2, 3))
