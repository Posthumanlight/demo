class_name ExtraTurnGrantedEvent
extends BattleEvent
## A unit was granted a full extra turn right after the current turn (abilities.md §6, Rally). The turn
## itself is announced later by the usual turn_started.

const TYPE := &"extra_turn_granted"

var unit_id: int


func _init(p_unit_id: int) -> void:
	unit_id = p_unit_id


static func from_dict(d: Dictionary) -> ExtraTurnGrantedEvent:
	return new(int(d["unit"]))


func event_type() -> StringName:
	return TYPE


func target_unit_id() -> int:
	return unit_id


func _payload() -> Dictionary:
	return {"unit": unit_id}
