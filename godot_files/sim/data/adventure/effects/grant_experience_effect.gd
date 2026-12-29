class_name GrantExperienceEffect
extends VisitEffect
## The visiting hero gains `amount` experience.

@export var amount := 0


func describe() -> String:
	return "Visit: %d experience" % amount


func apply(context: RefCounted) -> void:
	(context as VisitContext).gain_experience(amount)


func validate(_resource_ids: Array[StringName]) -> PackedStringArray:
	return PackedStringArray(["the experience must be >= 1"]) if amount < 1 else PackedStringArray()
