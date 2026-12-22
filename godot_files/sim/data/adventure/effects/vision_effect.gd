class_name VisionEffect
extends PassiveEffect
## The owner sees armies within `radius` tiles.

@export var radius := 0


func describe() -> String:
	return "Vision radius %d" % radius


func validate(_resource_ids: Array[StringName]) -> PackedStringArray:
	return PackedStringArray(["the vision radius must be >= 1"]) if radius < 1 else PackedStringArray()
