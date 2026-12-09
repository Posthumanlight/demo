class_name BattleEvent
extends RefCounted
## Something that happened in the battle. Produced by order handlers; the client
## animates only from events, and they are what gets sent over the network / stored for replays.

## Bump when the serialized shape of any event changes.
const VERSION := 1


## Stable type id used for serialization. Subclasses must override.
func event_type() -> StringName:
	push_error("%s must override event_type()" % get_script().resource_path)
	assert(false)
	return &""


func to_dict() -> Dictionary:
	var d := _payload()
	d["type"] = String(event_type())
	d["v"] = VERSION
	return d


## Event-specific fields for serialization. Subclasses must override.
func _payload() -> Dictionary:
	push_error("%s must override _payload()" % get_script().resource_path)
	assert(false)
	return {}
