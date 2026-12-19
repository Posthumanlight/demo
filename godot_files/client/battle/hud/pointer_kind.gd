class_name PointerKind
extends RefCounted
## What kind of pointer input an event is. Hover is a desktop shortcut: touch-emulated mouse motion and motion
## with a button held (a camera drag) never count.


static func is_hover(event: InputEvent) -> bool:
	var motion := event as InputEventMouseMotion
	if motion == null:
		return false
	return motion.device != InputEvent.DEVICE_ID_EMULATION and motion.button_mask == 0
