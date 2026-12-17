class_name KeyboardCameraInput
extends CameraInput
## Keys: zoom in/out steps at the screen centre (held keys repeat), held pan keys move the view at a speed
## proportional to the camera distance (the same speed on screen at any zoom). Actions: CameraInputActions.


func _init() -> void:
	CameraInputActions.ensure_registered()


func handle(event: InputEvent, rig: CameraRig) -> bool:
	var direction := 0.0
	if event.is_action_pressed(CameraInputActions.ZOOM_IN, true):
		direction = -1.0
	elif event.is_action_pressed(CameraInputActions.ZOOM_OUT, true):
		direction = 1.0
	else:
		return false
	rig.zoom_at(direction * rig.profile.zoom_step, rig.viewport_size() * 0.5)
	return true


func tick(delta: float, rig: CameraRig) -> void:
	var axis := Input.get_vector(CameraInputActions.PAN_LEFT, CameraInputActions.PAN_RIGHT,
			CameraInputActions.PAN_UP, CameraInputActions.PAN_DOWN)
	if axis.is_zero_approx():
		return
	rig.pan_view(Vector2(axis.x, -axis.y) * rig.profile.key_pan_speed * rig.current_distance() * delta)
