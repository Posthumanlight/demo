class_name GuardMetEvent
extends AdventureEvent
## A hero came next to a neutral guard and has to fight it.

const TYPE := &"guard_met"

var hero_id: int
var guard_id: int
var strength: int


func _init(p_hero_id: int, p_guard_id: int, p_strength: int) -> void:
	hero_id = p_hero_id
	guard_id = p_guard_id
	strength = p_strength


static func from_dict(d: Dictionary) -> GuardMetEvent:
	return new(int(d["hero"]), int(d["guard"]), int(d["strength"]))


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"hero": hero_id, "guard": guard_id, "strength": strength}
