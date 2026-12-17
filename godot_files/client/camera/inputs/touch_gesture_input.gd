class_name TouchGestureInput
extends CameraInput
## Two fingers steer the camera: the pinch zooms about the fingers' midpoint and moving the midpoint drags
## the ground. Reads raw screen touches (Android and Windows touchscreens alike); OS gesture events are
## ignored so nothing zooms twice. A lone first finger is left alone: it is a tap (mouse emulation).

var _gesture := TwoFingerGesture.new()


func handle(event: InputEvent, rig: CameraRig) -> bool:
	var touch := event as InputEventScreenTouch
	if touch != null:
		var was_active := _gesture.is_active()
		if _gesture.touch(touch.index, touch.position, touch.pressed):
			rig.gesture_started.emit()
		return was_active or _gesture.is_active() or touch.index > 0
	var drag := event as InputEventScreenDrag
	if drag != null:
		var step := _gesture.drag(drag.index, drag.position)
		if step != null:
			rig.pan_screen(step.from_midpoint, step.to_midpoint)
			rig.zoom_at(CameraMath.zoom_delta_for_scale(step.scale, rig.min_distance(), rig.max_distance()),
					step.to_midpoint)
		return _gesture.is_active() or drag.index > 0
	return false
