extends GutTest
## ContactMeasurer: where a clip's strikes are and how a body becomes hit shapes. The shipped models' numbers are
## checked in test_unit_visual_data.gd and test_melee_contact.gd.


func test_a_strike_is_where_the_reach_first_gets_to_its_peak() -> void:
	var curve := PackedFloat32Array([0.2, 0.3, 0.6, 0.99, 1.0, 1.0, 0.9, 0.4, 0.2])
	assert_eq(ContactMeasurer.peak_starts(curve, 0.85, 0.02), PackedInt32Array([3]))


func test_a_weapon_can_strike_twice() -> void:
	var curve := PackedFloat32Array([0.2, 0.9, 0.5, 0.3, 0.7, 1.0, 0.4])
	assert_eq(ContactMeasurer.peak_starts(curve, 0.85, 0.02), PackedInt32Array([1, 5]))


func test_a_wind_up_is_not_a_strike() -> void:
	var curve := PackedFloat32Array([0.5, 0.7, 0.5, 0.4, 1.0, 0.5])
	assert_eq(ContactMeasurer.peak_starts(curve, 0.85, 0.02), PackedInt32Array([4]))


func test_a_weapons_line_runs_from_its_far_end_to_its_front_most_point() -> void:
	var spear := PackedVector3Array([Vector3(0.0, 1.0, 0.2), Vector3(0.1, 1.0, 1.5), Vector3(0.0, 1.0, -0.5)])
	assert_eq(ContactMeasurer.weapon_line(spear), PackedVector3Array([Vector3(0.0, 1.0, -0.5), Vector3(0.1, 1.0, 1.5)]))
	assert_eq(ContactMeasurer.weapon_line(spear, Vector3.FORWARD)[1], Vector3(0.0, 1.0, -0.5), "front is the unit's")


func test_surface_depths_are_where_the_line_crosses_the_mesh() -> void:
	var triangle := PackedVector3Array([Vector3(-1.0, 0.0, 0.5), Vector3(1.0, 0.0, 0.5), Vector3(0.0, 2.0, 0.5)])
	var indices := PackedInt32Array([0, 1, 2])
	assert_eq(ContactMeasurer.surface_depths(triangle, indices, 0.0, 0.5), PackedFloat32Array([0.5]))
	assert_eq(ContactMeasurer.surface_depths(triangle, indices, 0.9, 1.5).size(), 0)


## The Magi's robe is not weighted to its spine: slices still close the body, so no thrust slips through it.
func test_a_robed_body_has_no_gaps() -> void:
	var visual: UnitVisualDef = load(ContentIndex.paths_by_stem(UnitVisualCatalog.VISUALS_ROOT).value[&"magi_noviate"])
	var measurer := ContactMeasurer.open(visual, self)
	visual = visual.duplicate()
	visual.hurt_body = measurer.measure_body(visual.clips[UnitAction.IDLE])
	measurer.model.free()
	var figure := ModelFigure.create(visual)
	add_child_autofree(figure)
	for height: float in [0.3, 0.4, 0.5, 0.6, 0.65, 0.7, 0.75, 0.8, 0.85, 0.9]:
		var volume := figure.hit_volume()
		assert_lt(volume.gap(Vector3(0.06, height, 1.0), Vector3(0.06, height, 0.0)), 0.0, "at %.2f m" % height)


## The front of a ball of radius 0.1 whose centre is 0.05 in front of the body's.
func _ball() -> PackedVector3Array:
	var fronts := PackedVector3Array()
	for i in range(-9, 10):
		for j in range(-4, 5):
			var at := Vector2(i, j) * 0.01
			if at.length() < 0.1:
				fronts.append(Vector3(at.x, at.y, 0.05 + sqrt(0.01 - at.length_squared())))
	return fronts


## A round body gets a round front: a wide flat capsule would hold blades off its sides.
func test_the_front_fit_prefers_the_bodys_own_curve() -> void:
	var round_fit := ContactMeasurer.front_fit(_ball(), 0.0, 0.0, 0.1, 0.1)
	assert_almost_eq(round_fit.x, 0.05, 0.0001)
	assert_almost_eq(round_fit.y, 0.0, 0.0001)
	assert_gt(ContactMeasurer.front_fit(_ball(), 0.0, 0.08, 0.1, 0.1).y, 0.005)


## A capsule thinner than its slice leaves a gap above and below it: that counts as wrong.
func test_the_front_fit_punishes_gaps() -> void:
	assert_gt(ContactMeasurer.front_fit(_ball(), 0.0, 0.08, 0.02, 0.1).y, 0.04)
