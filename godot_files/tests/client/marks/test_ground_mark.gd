extends GutTest
## Round marks on the ground: one shader on a flat square (docs/combat design/combat-ui.md §1.4).


func _parameter(mesh: Mesh, id: StringName) -> Variant:
	return (mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter(id)


func test_a_mark_is_two_triangles() -> void:
	for mesh: Mesh in [GroundMark.ring(0.38, 0.46, Color.RED), GroundMark.disc(0.4, Color.RED, 0.05)]:
		assert_eq(mesh.get_faces().size() / 3, 2)


func test_the_square_holds_the_whole_mark() -> void:
	var box := GroundMark.ring(0.38, 0.46, Color.RED, 0.05).get_aabb()
	assert_gte(box.size.x, 2.0 * (0.46 + 0.05))
	assert_eq([box.size.x, box.size.y], [box.size.z, 0.0], "a flat square")


func test_a_ring_has_a_hole_and_a_disc_has_none() -> void:
	assert_eq(_parameter(GroundMark.ring(0.38, 0.46, Color.RED), &"inner"), 0.38)
	assert_eq(_parameter(GroundMark.disc(0.4, Color.RED), &"inner"), 0.0)


func test_a_picture_fits_into_its_disc() -> void:
	var icon := PlaceholderTexture2D.new()
	var mesh := GroundMark.disc(0.4, Color.RED, 0.0, icon)
	assert_same(_parameter(mesh, &"icon"), icon)
	var size: float = _parameter(mesh, &"icon_size")
	assert_between(size, 0.4, 0.8 / sqrt(2.0) + 0.001, "its corners stay inside")
	assert_eq(_parameter(GroundMark.disc(0.4, Color.RED), &"icon_size"), 0.0)


func test_colour_can_change() -> void:
	var mesh := GroundMark.ring(0.38, 0.46, Color.RED)
	assert_eq(GroundMark.color_of(mesh), Color.RED)
	GroundMark.set_color(mesh, Color.BLUE)
	assert_eq(GroundMark.color_of(mesh), Color.BLUE)


func test_a_node_casts_no_shadow_and_has_its_place_in_the_order() -> void:
	var mark: MeshInstance3D = autofree(GroundMark.node(GroundMark.ring(0.38, 0.46, Color.RED)))
	assert_eq(mark.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(mark.position, Vector3(0.0, GroundMark.LIFT, 0.0))
	assert_eq(mark.mesh.surface_get_material(0).render_priority, RenderOrder.MARK)
	var under: MeshInstance3D = autofree(GroundMark.node(GroundMark.disc(0.6, Color.RED), RenderOrder.MARK_UNDER))
	assert_eq(under.mesh.surface_get_material(0).render_priority, RenderOrder.MARK_UNDER)
