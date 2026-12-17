class_name WheelZoomInput
extends CameraInput
## The mouse wheel zooms toward the cursor, one profile.zoom_step per notch. Smooth-scrolling devices
## (touchpads, including a Windows touchpad pinch, which arrives as Ctrl+wheel) send fractional factors.


func handle(event: InputEvent, rig: CameraRig) -> bool:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return false
	var direction := 0.0
	if button.button_index == MOUSE_BUTTON_WHEEL_UP:
		direction = -1.0
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		direction = 1.0
	else:
		return false
	var factor := button.factor if button.factor > 0.0 else 1.0
	rig.zoom_at(direction * rig.profile.zoom_step * factor, button.position)
	return true
