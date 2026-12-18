extends GutTest
## A tap = left press and release within TapDetector.TAP_SLOP_PX (touch arrives as emulated mouse buttons).


func _button(pressed: bool, at: Vector2, index := MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = pressed
	e.position = at
	return e


func test_press_release_in_slop_is_tap() -> void:
	var taps := TapDetector.new()
	assert_false(taps.feed(_button(true, Vector2(100, 100))))
	assert_true(taps.feed(_button(false, Vector2(105, 103))))
	assert_eq(taps.tap_position, Vector2(105, 103))


func test_drag_is_not_tap() -> void:
	var taps := TapDetector.new()
	taps.feed(_button(true, Vector2(100, 100)))
	assert_false(taps.feed(_button(false, Vector2(100 + TapDetector.TAP_SLOP_PX + 1, 100))))


func test_cancel_drops_press() -> void:
	var taps := TapDetector.new()
	taps.feed(_button(true, Vector2(100, 100)))
	taps.cancel()
	assert_false(taps.feed(_button(false, Vector2(100, 100))))


func test_release_without_press_and_other_buttons_are_not_taps() -> void:
	var taps := TapDetector.new()
	assert_false(taps.feed(_button(false, Vector2(1, 1))))
	taps.feed(_button(true, Vector2(1, 1), MOUSE_BUTTON_RIGHT))
	assert_false(taps.feed(_button(false, Vector2(1, 1), MOUSE_BUTTON_RIGHT)))
	assert_false(taps.feed(InputEventKey.new()))
