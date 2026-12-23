extends GutTest
## CameraMath: pure camera geometry (zoom -> distance and pitch, pose -> transform, screen rays, pinch).

const EPS := 1e-4


func test_distance_is_exponential() -> void:
	assert_almost_eq(CameraMath.distance_at(0.0, 4.0, 16.0), 4.0, EPS)
	assert_almost_eq(CameraMath.distance_at(1.0, 4.0, 16.0), 16.0, EPS)
	assert_almost_eq(CameraMath.distance_at(0.5, 4.0, 16.0), 8.0, EPS)


func test_zoom_for_distance_inverts_distance_at() -> void:
	for zoom: float in [0.0, 0.3, 1.0]:
		var distance := CameraMath.distance_at(zoom, 18.0, 230.0)
		assert_almost_eq(CameraMath.zoom_for_distance(distance, 18.0, 230.0), zoom, 1e-5)
	assert_eq(CameraMath.zoom_for_distance(5.0, 18.0, 230.0), 0.0, "nearer than possible")
	assert_eq(CameraMath.zoom_for_distance(900.0, 18.0, 230.0), 1.0, "farther than possible")
	assert_eq(CameraMath.zoom_for_distance(30.0, 18.0, 18.0), 0.0, "nothing to zoom")


func test_distance_when_board_is_tiny() -> void:
	assert_almost_eq(CameraMath.distance_at(0.7, 4.0, 3.0), 4.0, EPS)


func test_pitch_curve() -> void:
	var profile := CameraProfile.new()
	assert_almost_eq(CameraMath.pitch_at(profile, 1.0), deg_to_rad(55.0), 1e-5)
	assert_almost_eq(CameraMath.pitch_at(profile, 0.0), deg_to_rad(35.0), 1e-5)
	assert_almost_eq(CameraMath.pitch_at(profile, 0.5), deg_to_rad(45.0), 1e-5)


## Fully zoomed out reproduces the fixed framing the sandbox used before the rig.
func test_fully_out_matches_old_framing() -> void:
	var profile := CameraProfile.new()
	var center := Vector3(6, 0, 4)
	var extent := maxf(12.0, 8.0 * 1.4) * 0.5
	var old_distance := extent / tan(deg_to_rad(45.0 * 0.5)) * 1.15
	var pitch := deg_to_rad(55.0)
	var expected := center + Vector3(0.0, sin(pitch), cos(pitch)) * old_distance
	var max_distance := CameraMath.fit_distance(Vector2(12, 8), 45.0, 1.15)
	assert_almost_eq(max_distance, old_distance, EPS)
	var xform := CameraMath.transform_for(CameraPose.new(center, 1.0), profile, max_distance)
	assert_almost_eq(xform.origin.distance_to(expected), 0.0, EPS)
	var forward := -xform.basis.z
	assert_almost_eq(forward.distance_to((center - xform.origin).normalized()), 0.0, EPS)


func test_screen_ray_matches_camera3d() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(800, 600)
	add_child_autofree(viewport)
	var camera := Camera3D.new()
	camera.fov = 45.0
	viewport.add_child(camera)
	var xform := Transform3D(Basis(), Vector3(3, 9, 12)).looking_at(Vector3(5, 0, 2), Vector3.UP)
	camera.global_transform = xform
	var size := Vector2(800, 600)
	for p: Vector2 in [Vector2(400, 300), Vector2(0, 0), Vector2(800, 0), Vector2(0, 600), Vector2(800, 600),
			Vector2(123, 456)]:
		var expected := camera.project_ray_normal(p)
		var actual := CameraMath.screen_ray_direction(xform, 45.0, size, p)
		assert_almost_eq(actual.distance_to(expected), 0.0, EPS, "ray at %s" % p)


func test_ground_under_centre_is_focus() -> void:
	var profile := CameraProfile.new()
	var pose := CameraPose.new(Vector3(4, 0, 3), 0.4)
	var xform := CameraMath.transform_for(pose, profile, 20.0)
	var size := Vector2(1000, 500)
	var hit: Variant = CameraMath.ground_under(xform, profile.fov_degrees, size, size * 0.5)
	assert_not_null(hit)
	assert_almost_eq((hit as Vector3).distance_to(pose.focus), 0.0, 1e-3)


func test_pinch_scale_to_zoom() -> void:
	assert_almost_eq(CameraMath.zoom_delta_for_scale(2.0, 4.0, 16.0), -0.5, EPS)
	assert_almost_eq(CameraMath.zoom_delta_for_scale(1.0, 4.0, 16.0), 0.0, EPS)
	assert_almost_eq(CameraMath.zoom_delta_for_scale(2.0, 4.0, 4.0), 0.0, EPS)
	assert_almost_eq(CameraMath.zoom_delta_for_scale(0.0, 4.0, 16.0), 0.0, EPS)
