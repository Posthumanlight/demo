class_name TriggerListener
extends TriggerRule
## An after-phase trigger: when an event of `event_type` is processed and the condition holds, run `action`
## (docs/design/conditions-and-events.md §4.2).
## Context roles: self = owner (null for global listeners), source / target = the event's units (living or
## corpse), ability = the event's ability tags, event = the event.

var event_type: StringName
var action: TriggerAction


func _init(p_id: StringName, p_event_type: StringName, p_action: TriggerAction, p_owner_id: int = NO_OWNER,
		p_condition: Condition = null) -> void:
	id = p_id
	event_type = p_event_type
	action = p_action
	owner_id = p_owner_id
	condition = p_condition
