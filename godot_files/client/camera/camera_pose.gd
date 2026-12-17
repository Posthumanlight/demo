class_name CameraPose
extends RefCounted
## Where a camera rig looks: the ground point it looks at, how far it is zoomed out and its heading.
## A value: the rig keeps a target pose and a current pose that eases toward it.

var focus: Vector3
## Normalised zoom: 0 = nearest, 1 = farthest.
var zoom: float
## Heading around the vertical axis, in radians (0 = looking toward -Z).
var yaw: float


func _init(p_focus := Vector3.ZERO, p_zoom := 1.0, p_yaw := 0.0) -> void:
	focus = p_focus
	zoom = p_zoom
	yaw = p_yaw


func copy() -> CameraPose:
	return get_script().new(focus, zoom, yaw)


## The pose `weight` of the way (clamped to 0..1) from this one to `target`.
func approached(target: CameraPose, weight: float) -> CameraPose:
	var w := clampf(weight, 0.0, 1.0)
	return get_script().new(focus.lerp(target.focus, w), lerpf(zoom, target.zoom, w), lerp_angle(yaw, target.yaw, w))


func is_near(other: CameraPose, epsilon := 0.0005) -> bool:
	return focus.distance_to(other.focus) <= epsilon and absf(zoom - other.zoom) <= epsilon \
			and absf(angle_difference(yaw, other.yaw)) <= epsilon
