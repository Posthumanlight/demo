extends GutTest


func _grid() -> BattleGrid:
	return BattleBuilder.new().map(["....", "....", "...."]).build().grid


func _mesh_vertices(mesh: ArrayMesh) -> PackedVector3Array:
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


func test_overlay_is_one_quad_over_the_board() -> void:
	var grid := _grid()
	var mesh := OverlaySurface.build(grid)
	var verts := _mesh_vertices(mesh)
	assert_eq(verts.size(), 4)
	assert_eq(mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size(), 6)
	var rect := BoardCoords.board_rect(grid)
	var box := mesh.get_aabb()
	assert_almost_eq(box.position.x, rect.position.x, 0.0001)
	assert_almost_eq(box.position.z, rect.position.y, 0.0001)
	assert_almost_eq(box.size.x, rect.size.x, 0.0001)
	assert_almost_eq(box.size.z, rect.size.y, 0.0001)
	for v in verts:
		assert_almost_eq(v.y, OverlaySurface.LIFT, 0.0001)


func test_uv_is_cell_space() -> void:
	var grid := _grid()
	var arrays := OverlaySurface.build(grid).surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in verts.size():
		assert_eq(uvs[i], Vector2(verts[i].x, verts[i].z))
	assert_true(uvs.has(Vector2(0, 0)))
	assert_true(uvs.has(Vector2(grid.width, grid.height)))


func test_normals_point_up() -> void:
	var normals: PackedVector3Array = OverlaySurface.build(_grid()).surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	for n in normals:
		assert_lt(n.distance_to(Vector3.UP), 0.001)


func test_alpha_for_defaults_to_opaque() -> void:
	var palette := TerrainPalette.new()
	assert_eq(palette.alpha_for(&"open"), 1.0)
	assert_eq(palette.alpha_for(&"unknown"), 1.0)
	assert_almost_eq(palette.alpha_for(&"forest"), 0.45, 0.0001)
