extends GutTest
## MouseDragPanInput: dragging with the right button held grabs the board; the grabbed ground point stays
## under the cursor at once (no easing).

const AREA := Rect2(0, 0, 24, 16)

var rig: CameraRig
var input: MouseDragPanInput


func before_each() -> void:
	rig = CameraRig.new()
	var profile := CameraProfile.new()
	profile.smoothing = 12.0  # the drag must not wait for the easing
	rig.profile = profile
	add_child_autofree(rig)
	rig.frame_area(AREA)
	rig.zoom_at(-0.5, rig.viewport_size() * 0.5)
	rig.snap()
	input = MouseDragPanInput.new()


func _button(index: MouseButton, position: Vector2, pressed: bool) -> bool:
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = pressed
	e.position = position
	return input.handle(e, rig)


func _motion(position: Vector2, mask: int = MOUSE_BUTTON_MASK_RIGHT) -> bool:
	var e := InputEventMouseMotion.new()
	e.position = position
	e.button_mask = mask
	return input.handle(e, rig)


func _seen_ground(screen: Vector2) -> Vector3:
	return GroundPlane.intersect(rig.camera.project_ray_origin(screen), rig.camera.project_ray_normal(screen))


func _centre() -> Vector2:
	return rig.viewport_size() * 0.5


func test_right_drag_keeps_the_grabbed_point_under_the_cursor() -> void:
	var a := _centre()
	var grabbed := _seen_ground(a)
	_button(MOUSE_BUTTON_RIGHT, a, true)
	var b := a + Vector2(70, -40)
	assert_true(_motion(a + Vector2(30, -10)))
	assert_true(_motion(b))
	assert_almost_eq(_seen_ground(b).distance_to(grabbed), 0.0, 0.01)


func test_right_press_and_release_are_consumed() -> void:
	assert_true(_button(MOUSE_BUTTON_RIGHT, _centre(), true))
	assert_true(_button(MOUSE_BUTTON_RIGHT, _centre(), false))


func test_a_right_click_without_moving_does_nothing() -> void:
	var start := rig.target.focus
	_button(MOUSE_BUTTON_RIGHT, _centre(), true)
	_button(MOUSE_BUTTON_RIGHT, _centre(), false)
	assert_eq(rig.target.focus, start)


func test_other_buttons_are_ignored() -> void:
	var start := rig.target.copy()
	assert_false(_button(MOUSE_BUTTON_LEFT, _centre(), true))
	assert_false(_button(MOUSE_BUTTON_MIDDLE, _centre(), true))
	assert_false(_button(MOUSE_BUTTON_WHEEL_UP, _centre(), true))
	assert_false(_motion(_centre() + Vector2(50, 0), MOUSE_BUTTON_MASK_LEFT))
	assert_true(rig.target.is_near(start, 1e-6))


func test_motion_without_a_drag_is_ignored() -> void:
	var start := rig.target.focus
	assert_false(_motion(_centre() + Vector2(50, 0)))
	assert_eq(rig.target.focus, start)


func test_release_ends_the_drag() -> void:
	_button(MOUSE_BUTTON_RIGHT, _centre(), true)
	_button(MOUSE_BUTTON_RIGHT, _centre(), false)
	var start := rig.target.focus
	assert_false(_motion(_centre() + Vector2(50, 0)))
	assert_eq(rig.target.focus, start)


## The release happened outside the window: the next motion shows the button is up, so the drag ends.
func test_lost_release_ends_the_drag() -> void:
	_button(MOUSE_BUTTON_RIGHT, _centre(), true)
	var start := rig.target.focus
	assert_false(_motion(_centre() + Vector2(50, 0), 0))
	assert_false(_motion(_centre() + Vector2(90, 0)), "still over after the button comes back in a motion")
	assert_eq(rig.target.focus, start)


func test_drag_is_clamped_to_the_bounds() -> void:
	for i in 30:  # drag after drag toward the left, as far as the bounds allow
		_button(MOUSE_BUTTON_RIGHT, _centre(), true)
		_motion(_centre() + Vector2(-200, 0))
		_button(MOUSE_BUTTON_RIGHT, _centre() + Vector2(-200, 0), false)
	var allowed := AREA.grow(rig.profile.bounds_margin)
	assert_almost_eq(rig.target.focus.x, allowed.end.x, 1e-4)
