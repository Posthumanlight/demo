class_name SimEvent
extends RefCounted
## Something that happened in the simulation: base of every event family (BattleEvent, AdventureEvent). The client animates
## only from events, and they are what is sent over the network and stored for replays.


## Stable type id used for playback and serialization. Subclasses must override.
func event_type() -> StringName:
	push_error("%s must override event_type()" % get_script().resource_path)
	assert(false)
	return &""


## The family's serialization version; bump it when the serialized shape of any of its events changes.
func version() -> int:
	push_error("%s must override version()" % get_script().resource_path)
	assert(false)
	return 0


func to_dict() -> Dictionary:
	var d := _payload()
	d["type"] = String(event_type())
	d["v"] = version()
	return d


## Event-specific fields for serialization. Subclasses must override.
func _payload() -> Dictionary:
	push_error("%s must override _payload()" % get_script().resource_path)
	assert(false)
	return {}
