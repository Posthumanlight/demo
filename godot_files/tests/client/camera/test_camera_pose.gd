extends GutTest
## CameraPose: the value the camera rig eases between (focus, zoom, yaw).


func _pose(focus: Vector3, zoom: float, yaw := 0.0) -> CameraPose:
	return CameraPose.new(focus, zoom, yaw)


func test_weight_zero_keeps_the_start() -> void:
	var a := _pose(Vector3(1, 0, 2), 0.2)
	var out := a.approached(_pose(Vector3(5, 0, 6), 1.0), 0.0)
	assert_eq(out.focus, Vector3(1, 0, 2))
	assert_eq(out.zoom, 0.2)


func test_weight_one_reaches_the_target() -> void:
	var out := _pose(Vector3(1, 0, 2), 0.2).approached(_pose(Vector3(5, 0, 6), 1.0, 0.5), 1.0)
	assert_eq(out.focus, Vector3(5, 0, 6))
	assert_almost_eq(out.zoom, 1.0, 1e-6)
	assert_almost_eq(out.yaw, 0.5, 1e-6)


func test_half_weight_is_halfway() -> void:
	var out := _pose(Vector3(0, 0, 0), 0.0).approached(_pose(Vector3(4, 0, 2), 1.0), 0.5)
	assert_eq(out.focus, Vector3(2, 0, 1))
	assert_almost_eq(out.zoom, 0.5, 1e-6)


func test_weight_is_clamped() -> void:
	var out := _pose(Vector3(0, 0, 0), 0.0).approached(_pose(Vector3(4, 0, 2), 1.0), 2.0)
	assert_eq(out.focus, Vector3(4, 0, 2))
	assert_almost_eq(out.zoom, 1.0, 1e-6)


func test_copy_is_independent() -> void:
	var a := _pose(Vector3(1, 0, 2), 0.3)
	var b := a.copy()
	b.focus = Vector3(9, 0, 9)
	b.zoom = 0.9
	assert_eq(a.focus, Vector3(1, 0, 2))
	assert_eq(a.zoom, 0.3)


func test_is_near() -> void:
	var a := _pose(Vector3(1, 0, 2), 0.3)
	assert_true(a.is_near(_pose(Vector3(1.0001, 0, 2), 0.3001)))
	assert_false(a.is_near(_pose(Vector3(1.1, 0, 2), 0.3)))
	assert_false(a.is_near(_pose(Vector3(1, 0, 2), 0.35)))
