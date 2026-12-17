class_name CameraInputActions
extends RefCounted
## The camera's input actions and their default keys. Pan keys are physical (WASD sits in the same place on any
## layout); zoom keys are logical (the key printed + or -, wherever the layout puts it).
## Registered at runtime, only for actions that don't exist yet, so bindings set in the project settings
## (or a future rebinding screen) win. Q/E are kept free for camera rotation.

const PAN_LEFT := &"camera_pan_left"
const PAN_RIGHT := &"camera_pan_right"
const PAN_UP := &"camera_pan_up"
const PAN_DOWN := &"camera_pan_down"
const ZOOM_IN := &"camera_zoom_in"
const ZOOM_OUT := &"camera_zoom_out"

## Matched by key position.
const PHYSICAL_KEYS := {
	PAN_LEFT: [KEY_A, KEY_LEFT],
	PAN_RIGHT: [KEY_D, KEY_RIGHT],
	PAN_UP: [KEY_W, KEY_UP],
	PAN_DOWN: [KEY_S, KEY_DOWN],
}
## Matched by the layout's key (US '=' is the unshifted '+' key; other layouts have their own '+').
const LOGICAL_KEYS := {
	ZOOM_IN: [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD],
	ZOOM_OUT: [KEY_MINUS, KEY_KP_SUBTRACT],
}


## Adds every missing camera action with its default keys. Safe to call any number of times.
static func ensure_registered() -> void:
	_register(PHYSICAL_KEYS, true)
	_register(LOGICAL_KEYS, false)


static func _register(keys: Dictionary, physical: bool) -> void:
	for action: StringName in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in keys[action]:
			var event := InputEventKey.new()
			if physical:
				event.physical_keycode = key
			else:
				event.keycode = key
			InputMap.action_add_event(action, event)
