class_name GrantExperienceEffect
extends VisitEffect
## The visiting hero gains `amount` experience.

@export var amount := 0


func describe() -> String:
	return "Visit: %d experience" % amount


func opens_a_window() -> bool:
	return true


## Heroes have no experience yet: the object's placeholder window opens, and the visit is not used up.
func apply(context: RefCounted) -> void:
	var visit := context as VisitContext
	visit.open_screen(visit.def.id)


func validate(_resource_ids: Array[StringName]) -> PackedStringArray:
	return PackedStringArray(["the experience must be >= 1"]) if amount < 1 else PackedStringArray()
