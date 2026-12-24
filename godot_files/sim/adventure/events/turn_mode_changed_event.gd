class_name TurnModeChangedEvent
extends AdventureEvent
## From now on turns are simultaneous, or go one after another.

const TYPE := &"turn_mode_changed"

var mode: AdventureMatch.Mode


func _init(p_mode: AdventureMatch.Mode) -> void:
	mode = p_mode


static func from_dict(d: Dictionary) -> TurnModeChangedEvent:
	return new(int(d["mode"]) as AdventureMatch.Mode)


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"mode": mode}
