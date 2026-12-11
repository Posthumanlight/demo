class_name TriggerSkippedEvent
extends BattleEvent
## A trigger would have fired past the chain limit and was skipped (conditions-and-events.md §4.2).
## Recorded so chains are traceable and data loops are visible; never dispatched to listeners.

const TYPE := &"trigger_skipped"

var trigger_id: StringName
## The depth the trigger's events would have had.
var skipped_depth: int


func _init(p_trigger_id: StringName, p_skipped_depth: int) -> void:
	trigger_id = p_trigger_id
	skipped_depth = p_skipped_depth


static func from_dict(d: Dictionary) -> TriggerSkippedEvent:
	return TriggerSkippedEvent.new(StringName(d["trigger"]), int(d["skipped_depth"]))


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"trigger": String(trigger_id), "skipped_depth": skipped_depth}
