class_name OpenScreenEffect
extends VisitEffect
## Opens an interaction screen (city, market…). The client maps the screen id to a scene.

@export var screen: StringName


func describe() -> String:
	return "Opens the %s screen" % String(screen).replace("_", " ")


func window(_def: MapObjectDef) -> StringName:
	return screen


func apply(context: RefCounted) -> void:
	(context as VisitContext).open_screen(screen)


func validate(_resource_ids: Array[StringName]) -> PackedStringArray:
	return PackedStringArray(["no screen to open"]) if screen == &"" else PackedStringArray()
