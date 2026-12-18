class_name TapDetector
extends RefCounted
## Turns left-button presses and releases into taps: a release within TAP_SLOP_PX of its press is a tap; more is a
## drag (camera pan). Touch arrives as emulated mouse buttons, so this covers phones too. Shared by the battle
## controllers.

const TAP_SLOP_PX := 10.0

## Where the last tap landed (screen position of the release).
var tap_position := Vector2.ZERO
var _press_position := Vector2.ZERO
var _pressing := false


## Feeds an input event; true if it completes a tap (then `tap_position` is set).
func feed(event: InputEvent) -> bool:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return false
	if button.pressed:
		_press_position = button.position
		_pressing = true
		return false
	if not _pressing:
		return false
	_pressing = false
	if button.position.distance_to(_press_position) > TAP_SLOP_PX:
		return false
	tap_position = button.position
	return true


## Drops a press in progress, so its release is not a tap (e.g. a second finger started a camera gesture).
func cancel() -> void:
	_pressing = false
