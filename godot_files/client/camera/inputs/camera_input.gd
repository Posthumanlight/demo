class_name CameraInput
extends RefCounted
## One way of steering a CameraRig (a gesture, the wheel, keys). Inputs only call the rig's public verbs
## (zoom_at, pan_screen, pan_view); a new control is a new subclass, installed by the composition root.


## Reacts to an unhandled input event. True = consumed (later inputs don't see it).
func handle(_event: InputEvent, _rig: CameraRig) -> bool:
	return false


## Per-frame work (held keys), before the rig eases toward its target.
func tick(_delta: float, _rig: CameraRig) -> void:
	pass
