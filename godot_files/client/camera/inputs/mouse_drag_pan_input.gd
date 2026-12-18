class_name MouseDragPanInput
extends CameraInput
## Desktop pan: hold the right mouse button and drag; the grabbed ground point stays under the cursor, with no
## easing. A right click without moving does nothing. Taps use the left button only, so they never conflict.
## A release lost outside the window ends the drag at the next motion (its button mask shows the button is up).

var _dragging := false
var _last := Vector2.ZERO


func handle(event: InputEvent, rig: CameraRig) -> bool:
	var button := event as InputEventMouseButton
	if button != null:
		if button.button_index != MOUSE_BUTTON_RIGHT:
			return false
		_dragging = button.pressed
		_last = button.position
		return true
	var motion := event as InputEventMouseMotion
	if motion == null or not _dragging:
		return false
	if motion.button_mask & MOUSE_BUTTON_MASK_RIGHT == 0:
		_dragging = false
		return false
	rig.pan_screen(_last, motion.position, true)
	_last = motion.position
	return true
