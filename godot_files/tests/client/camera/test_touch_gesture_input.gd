extends GutTest
## TouchGestureInput: two fingers pinch-zoom and pan a CameraRig; one finger is left to taps.

var rig: CameraRig
var input: TouchGestureInput


func before_each() -> void:
	rig = CameraRig.new()
	var profile := CameraProfile.new()
	profile.smoothing = 0.0
	rig.profile = profile
	add_child_autofree(rig)
	rig.frame_area(Rect2(0, 0, 24, 16))
	rig.zoom_at(-0.5, rig.viewport_size() * 0.5)
	rig.snap()
	input = TouchGestureInput.new()


func _touch(index: int, position: Vector2, pressed: bool) -> bool:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = position
	e.pressed = pressed
	return input.handle(e, rig)


func _drag(index: int, position: Vector2) -> bool:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = position
	return input.handle(e, rig)


func test_second_finger_emits_gesture_started() -> void:
	watch_signals(rig)
	_touch(0, Vector2(300, 300), true)
	assert_signal_not_emitted(rig, "gesture_started")
	_touch(1, Vector2(500, 300), true)
	assert_signal_emitted(rig, "gesture_started")


func test_pinch_out_zooms_in() -> void:
	var start := rig.target.zoom
	_touch(0, Vector2(300, 300), true)
	_touch(1, Vector2(400, 300), true)
	_drag(1, Vector2(600, 300))
	assert_lt(rig.target.zoom, start)


func test_pinch_in_zooms_out() -> void:
	var start := rig.target.zoom
	_touch(0, Vector2(300, 300), true)
	_touch(1, Vector2(600, 300), true)
	_drag(1, Vector2(400, 300))
	assert_gt(rig.target.zoom, start)


func test_two_finger_drag_pans() -> void:
	var start := rig.target.focus
	_touch(0, Vector2(300, 300), true)
	_touch(1, Vector2(500, 300), true)
	_drag(0, Vector2(350, 300))
	_drag(1, Vector2(550, 300))
	assert_lt(rig.target.focus.x, start.x, "the board follows the fingers to the right")


func test_lone_finger_is_not_consumed() -> void:
	assert_false(_touch(0, Vector2(300, 300), true))
	assert_false(_drag(0, Vector2(320, 300)))
	assert_false(_touch(0, Vector2(320, 300), false))


func test_gesture_events_are_consumed() -> void:
	_touch(0, Vector2(300, 300), true)
	assert_true(_touch(1, Vector2(500, 300), true))
	assert_true(_drag(0, Vector2(310, 300)))


func test_other_events_are_ignored() -> void:
	assert_false(input.handle(InputEventMouseMotion.new(), rig))
