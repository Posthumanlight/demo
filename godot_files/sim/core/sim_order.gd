class_name SimOrder
extends RefCounted
## Something a player or AI asks the simulation to do: base of every order family (BattleOrder, AdventureOrder). Plain data;
## the rules live in the handler registered for the order's type.


## Stable type id used for dispatch and serialization. Subclasses must override.
func order_type() -> StringName:
	push_error("%s must override order_type()" % get_script().resource_path)
	assert(false)
	return &""


## The family's serialization version; bump it when the serialized shape of any of its orders changes.
func version() -> int:
	push_error("%s must override version()" % get_script().resource_path)
	assert(false)
	return 0


func to_dict() -> Dictionary:
	var d := _payload()
	d["type"] = String(order_type())
	d["v"] = version()
	return d


## Order-specific fields for serialization. Subclasses must override.
func _payload() -> Dictionary:
	push_error("%s must override _payload()" % get_script().resource_path)
	assert(false)
	return {}
