class_name ObjectTakenEvent
extends AdventureEvent
## A hero took a pickup; it is gone from the map.

const TYPE := &"object_taken"

var hero_id: int
var object_id: int


func _init(p_hero_id: int, p_object_id: int) -> void:
	hero_id = p_hero_id
	object_id = p_object_id


static func from_dict(d: Dictionary) -> ObjectTakenEvent:
	return new(int(d["hero"]), int(d["object"]))


func event_type() -> StringName:
	return TYPE


func used_id() -> int:
	return object_id


func _payload() -> Dictionary:
	return {"hero": hero_id, "object": object_id}
