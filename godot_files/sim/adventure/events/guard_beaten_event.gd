class_name GuardBeatenEvent
extends AdventureEvent
## A neutral guard is gone.

const TYPE := &"guard_beaten"

var hero_id: int
var guard_id: int


func _init(p_hero_id: int, p_guard_id: int) -> void:
	hero_id = p_hero_id
	guard_id = p_guard_id


static func from_dict(d: Dictionary) -> GuardBeatenEvent:
	return new(int(d["hero"]), int(d["guard"]))


func event_type() -> StringName:
	return TYPE


func used_id() -> int:
	return guard_id


func _payload() -> Dictionary:
	return {"hero": hero_id, "guard": guard_id}
