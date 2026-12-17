extends GutTest
## WheelZoomInput: wheel notches zoom toward the cursor.

var rig: CameraRig
var input: WheelZoomInput


func before_each() -> void:
	rig = CameraRig.new()
	var profile := CameraProfile.new()
	profile.smoothing = 0.0
	rig.profile = profile
	add_child_autofree(rig)
	rig.frame_area(Rect2(0, 0, 24, 16))
	rig.zoom_at(-0.5, rig.viewport_size() * 0.5)
	rig.snap()
	input = WheelZoomInput.new()


func _wheel(button: MouseButton, position: Vector2, factor := 1.0) -> bool:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = true
	e.position = position
	e.factor = factor
	return input.handle(e, rig)


func _seen_ground(screen: Vector2) -> Vector3:
	return GroundPlane.intersect(rig.camera.project_ray_origin(screen), rig.camera.project_ray_normal(screen))


func test_wheel_up_zooms_in_toward_the_cursor() -> void:
	var p := rig.viewport_size() * Vector2(0.7, 0.4)
	var before := _seen_ground(p)
	var start := rig.target.zoom
	assert_true(_wheel(MOUSE_BUTTON_WHEEL_UP, p))
	rig.snap()
	assert_almost_eq(rig.target.zoom, start - rig.profile.zoom_step, 1e-5)
	assert_almost_eq(_seen_ground(p).distance_to(before), 0.0, 0.01)


func test_wheel_down_zooms_out() -> void:
	var start := rig.target.zoom
	assert_true(_wheel(MOUSE_BUTTON_WHEEL_DOWN, rig.viewport_size() * 0.5))
	assert_almost_eq(rig.target.zoom, start + rig.profile.zoom_step, 1e-5)


func test_fractional_factor_scales_the_step() -> void:
	var start := rig.target.zoom
	_wheel(MOUSE_BUTTON_WHEEL_UP, rig.viewport_size() * 0.5, 0.5)
	assert_almost_eq(rig.target.zoom, start - rig.profile.zoom_step * 0.5, 1e-5)


func test_left_click_is_not_consumed() -> void:
	var start := rig.target.copy()
	assert_false(_wheel(MOUSE_BUTTON_LEFT, rig.viewport_size() * 0.5))
	assert_true(rig.target.is_near(start, 1e-6))


func test_wheel_release_is_ignored() -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_UP
	e.pressed = false
	var start := rig.target.zoom
	input.handle(e, rig)
	assert_eq(rig.target.zoom, start)
