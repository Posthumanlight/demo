class_name DayStartedEvent
extends AdventureEvent
## A new day: every hero can walk its whole way again.

const TYPE := &"day_started"

var day: int


func _init(p_day: int) -> void:
	day = p_day


static func from_dict(d: Dictionary) -> DayStartedEvent:
	return new(int(d["day"]))


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"day": day}
