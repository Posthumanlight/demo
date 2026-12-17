extends GutTest
## KeyboardCameraInput and CameraInputActions: +/- zoom at the screen centre, WASD / arrows pan.

var rig: CameraRig
var input: KeyboardCameraInput


func before_each() -> void:
	rig = CameraRig.new()
	var profile := CameraProfile.new()
	profile.smoothing = 0.0
	rig.profile = profile
	add_child_autofree(rig)
	rig.frame_area(Rect2(0, 0, 24, 16))
	rig.zoom_at(-0.5, rig.viewport_size() * 0.5)
	rig.snap()
	input = KeyboardCameraInput.new()


func after_each() -> void:
	for action: StringName in [CameraInputActions.PAN_UP, CameraInputActions.PAN_RIGHT]:
		Input.action_release(action)
	if InputMap.has_action(CameraInputActions.ZOOM_IN):
		InputMap.erase_action(CameraInputActions.ZOOM_IN)
	CameraInputActions.ensure_registered()


## A key press as the OS reports it: the physical key position and, when given, the layout's logical key.
func _key(physical: Key, logical: Key = KEY_NONE) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = physical
	e.keycode = logical if logical != KEY_NONE else physical
	e.pressed = true
	return e


func test_actions_registered_once() -> void:
	CameraInputActions.ensure_registered()
	CameraInputActions.ensure_registered()
	assert_eq(InputMap.action_get_events(CameraInputActions.ZOOM_IN).size(), 3)
	assert_eq(InputMap.action_get_events(CameraInputActions.PAN_LEFT).size(), 2)


func test_default_keys() -> void:
	assert_true(_key(KEY_W).is_action(CameraInputActions.PAN_UP))
	assert_true(_key(KEY_UP).is_action(CameraInputActions.PAN_UP))
	assert_true(_key(KEY_A).is_action(CameraInputActions.PAN_LEFT))
	assert_true(_key(KEY_S).is_action(CameraInputActions.PAN_DOWN))
	assert_true(_key(KEY_RIGHT).is_action(CameraInputActions.PAN_RIGHT))
	assert_true(_key(KEY_EQUAL).is_action(CameraInputActions.ZOOM_IN))
	assert_true(_key(KEY_KP_ADD).is_action(CameraInputActions.ZOOM_IN))
	assert_true(_key(KEY_MINUS).is_action(CameraInputActions.ZOOM_OUT))
	assert_true(_key(KEY_KP_SUBTRACT).is_action(CameraInputActions.ZOOM_OUT))


## Zoom keys follow the printed key, not its position: a German '+' sits where US ']' is, AZERTY '-' on the 6 key.
func test_zoom_keys_follow_the_layout() -> void:
	assert_true(_key(KEY_BRACKETRIGHT, KEY_PLUS).is_action(CameraInputActions.ZOOM_IN), "German +")
	assert_true(_key(KEY_SLASH, KEY_MINUS).is_action(CameraInputActions.ZOOM_OUT), "German -")
	assert_true(_key(KEY_6, KEY_MINUS).is_action(CameraInputActions.ZOOM_OUT), "AZERTY -")
	assert_false(_key(KEY_BRACKETRIGHT, KEY_BRACKETRIGHT).is_action(CameraInputActions.ZOOM_IN), "US ]")


func test_existing_binding_kept() -> void:
	InputMap.erase_action(CameraInputActions.ZOOM_IN)
	InputMap.add_action(CameraInputActions.ZOOM_IN)
	InputMap.action_add_event(CameraInputActions.ZOOM_IN, _key(KEY_F))
	CameraInputActions.ensure_registered()
	var events := InputMap.action_get_events(CameraInputActions.ZOOM_IN)
	assert_eq(events.size(), 1)
	assert_false(_key(KEY_EQUAL).is_action(CameraInputActions.ZOOM_IN))


func test_zoom_in_key() -> void:
	var start := rig.target.zoom
	assert_true(input.handle(_key(KEY_EQUAL), rig))
	assert_almost_eq(rig.target.zoom, start - rig.profile.zoom_step, 1e-5)


func test_zoom_out_action() -> void:
	var start := rig.target.zoom
	var e := InputEventAction.new()
	e.action = CameraInputActions.ZOOM_OUT
	e.pressed = true
	assert_true(input.handle(e, rig))
	assert_almost_eq(rig.target.zoom, start + rig.profile.zoom_step, 1e-5)


func test_held_zoom_key_repeats() -> void:
	var e := _key(KEY_EQUAL)
	e.echo = true
	var start := rig.target.zoom
	input.handle(e, rig)
	assert_lt(rig.target.zoom, start)


func test_other_keys_are_not_consumed() -> void:
	assert_false(input.handle(_key(KEY_W), rig), "pan keys are polled in tick, not consumed")
	assert_false(input.handle(_key(KEY_Z), rig))


func test_held_pan_key_moves_focus() -> void:
	var start := rig.target.focus
	Input.action_press(CameraInputActions.PAN_UP)
	input.tick(0.5, rig)
	assert_lt(rig.target.focus.z, start.z)
	assert_almost_eq(rig.target.focus.x, start.x, 1e-5)


func test_pan_speed_scales_with_distance() -> void:
	var start := rig.target.focus
	Input.action_press(CameraInputActions.PAN_RIGHT)
	input.tick(0.25, rig)
	var expected := rig.profile.key_pan_speed * rig.current_distance() * 0.25
	assert_almost_eq(rig.target.focus.x - start.x, expected, 1e-4)


func test_no_keys_no_pan() -> void:
	var start := rig.target.focus
	input.tick(0.5, rig)
	assert_eq(rig.target.focus, start)
