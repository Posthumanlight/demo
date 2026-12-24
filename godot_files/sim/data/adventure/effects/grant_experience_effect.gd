class_name GrantExperienceEffect
extends VisitEffect
## The visiting hero gains `amount` experience.

@export var amount := 0


func describe() -> String:
	return "Visit: %d experience" % amount


## The object's placeholder.
func window(def: MapObjectDef) -> StringName:
	return def.id


## Heroes have no experience yet: the object's placeholder window opens, and the visit is not used up.
func apply(context: RefCounted) -> void:
	var visit := context as VisitContext
	visit.open_screen(window(visit.def))


func validate(_resource_ids: Array[StringName]) -> PackedStringArray:
	return PackedStringArray(["the experience must be >= 1"]) if amount < 1 else PackedStringArray()
