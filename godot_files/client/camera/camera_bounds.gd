class_name CameraBounds
extends RefCounted
## Where a camera rig's focus may go. The base class is the unbounded case (a null object);
## subclasses clamp.


func clamp_focus(focus: Vector3) -> Vector3:
	return focus
