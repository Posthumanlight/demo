extends GutTest
## TwoFingerGesture: the pure tracker behind pinch zoom and two-finger pan.

var gesture: TwoFingerGesture


func before_each() -> void:
	gesture = TwoFingerGesture.new()


func _two_down(a: Vector2, b: Vector2) -> void:
	gesture.touch(0, a, true)
	gesture.touch(1, b, true)


func test_second_finger_starts_gesture() -> void:
	assert_false(gesture.touch(0, Vector2(100, 100), true))
	assert_false(gesture.is_active())
	assert_true(gesture.touch(1, Vector2(200, 100), true))
	assert_true(gesture.is_active())


func test_one_finger_drag_gives_no_step() -> void:
	gesture.touch(0, Vector2(100, 100), true)
	assert_null(gesture.drag(0, Vector2(150, 100)))


func test_spread_scales_and_midpoint_moves() -> void:
	_two_down(Vector2(100, 100), Vector2(200, 100))
	var step := gesture.drag(1, Vector2(300, 100))
	assert_not_null(step)
	assert_almost_eq(step.scale, 2.0, 1e-5)
	assert_eq(step.from_midpoint, Vector2(150, 100))
	assert_eq(step.to_midpoint, Vector2(200, 100))


func test_coincident_fingers_scale_is_one() -> void:
	_two_down(Vector2(100, 100), Vector2(100, 100))
	var step := gesture.drag(1, Vector2(150, 100))
	assert_not_null(step)
	assert_eq(step.scale, 1.0)


func test_lifting_a_finger_ends_the_gesture() -> void:
	_two_down(Vector2(100, 100), Vector2(200, 100))
	gesture.touch(1, Vector2(200, 100), false)
	assert_false(gesture.is_active())
	assert_null(gesture.drag(0, Vector2(120, 100)))


func test_lift_and_resume_does_not_jump() -> void:
	_two_down(Vector2(100, 100), Vector2(200, 100))
	gesture.touch(1, Vector2(200, 100), false)
	assert_true(gesture.touch(1, Vector2(400, 100), true), "the gesture starts again")
	var step := gesture.drag(1, Vector2(500, 100))
	assert_almost_eq(step.scale, 400.0 / 300.0, 1e-5, "relative to the new spread, not the old one")
	assert_eq(step.from_midpoint, Vector2(250, 100))


func test_third_finger_ignored() -> void:
	_two_down(Vector2(100, 100), Vector2(200, 100))
	assert_false(gesture.touch(2, Vector2(300, 300), true))
	assert_null(gesture.drag(2, Vector2(350, 300)))
	var step := gesture.drag(0, Vector2(50, 100))
	assert_almost_eq(step.scale, 1.5, 1e-5)


func test_reset_forgets_fingers() -> void:
	_two_down(Vector2(100, 100), Vector2(200, 100))
	gesture.reset()
	assert_false(gesture.is_active())
	assert_null(gesture.drag(1, Vector2(250, 100)))
