extends GutTest
## BlockFigure: the placeholder box. It has no clips, so the event animations use their generic effects.


func test_plays_nothing() -> void:
	var figure := BlockFigure.create(1, Color.RED, 0.0)
	add_child_autofree(figure)
	for action in [UnitAction.IDLE, UnitAction.ATTACK_RANGED, UnitAction.HIT, UnitAction.DEATH]:
		assert_true(figure.play(action).is_none(), action)


func test_top_height_matches_the_old_box() -> void:
	# The label sat at the old box's top + 0.35: body height 0.45 + 0.25 per size, plus the flying lift.
	assert_almost_eq(autofree(BlockFigure.create(1, Color.RED, 0.0)).top_height(), 0.7, 0.0001)
	assert_almost_eq(autofree(BlockFigure.create(2, Color.RED, 0.6)).top_height(), 1.55, 0.0001)


func test_body_radius_is_half_the_box() -> void:
	assert_almost_eq(autofree(BlockFigure.create(1, Color.RED, 0.0)).body_radius(), 0.35, 0.0001)
	assert_almost_eq(autofree(BlockFigure.create(2, Color.RED, 0.0)).body_radius(), 0.7, 0.0001)


func test_box_uses_the_colour() -> void:
	var figure := BlockFigure.create(1, Color.BLUE, 0.0)
	add_child_autofree(figure)
	var box := figure.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	assert_eq((box.mesh.material as StandardMaterial3D).albedo_color, Color.BLUE)
