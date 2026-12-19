extends GutTest


func test_emulated_motion_is_not_hover() -> void:
	var e := InputEventMouseMotion.new()
	e.device = InputEvent.DEVICE_ID_EMULATION
	assert_false(PointerKind.is_hover(e))
	e.device = 0
	assert_true(PointerKind.is_hover(e))
	e.button_mask = MOUSE_BUTTON_MASK_RIGHT
	assert_false(PointerKind.is_hover(e))


func test_other_events_are_not_hover() -> void:
	assert_false(PointerKind.is_hover(InputEventMouseButton.new()))
