class_name RectCameraBounds
extends CameraBounds
## Keeps the focus inside a ground rectangle (world X by Z), on the ground.

var _area: Rect2


func _init(area: Rect2) -> void:
	_area = area


func clamp_focus(focus: Vector3) -> Vector3:
	return Vector3(clampf(focus.x, _area.position.x, _area.end.x), 0.0,
			clampf(focus.z, _area.position.y, _area.end.y))
