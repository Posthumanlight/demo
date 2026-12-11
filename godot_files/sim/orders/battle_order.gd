class_name BattleOrder
extends RefCounted
## Base of everything a player or AI can ask the battle to do.
## Orders are plain data; validation and effects live in a BattleOrderHandler
## registered for the order's type (see BattleOrderProcessor).

## Bump when the serialized shape of any order changes.
const VERSION := 1


## Stable type id used for dispatch and serialization. Subclasses must override.
func order_type() -> StringName:
	push_error("%s must override order_type()" % get_script().resource_path)
	assert(false)
	return &""


## The actor (unit or commander) that issues the order; it must be the active actor. Subclasses must
## override.
func actor_id() -> int:
	push_error("%s must override actor_id()" % get_script().resource_path)
	assert(false)
	return -1


func to_dict() -> Dictionary:
	var d := _payload()
	d["type"] = String(order_type())
	d["v"] = VERSION
	return d


## Order-specific fields for serialization. Subclasses must override.
func _payload() -> Dictionary:
	push_error("%s must override _payload()" % get_script().resource_path)
	assert(false)
	return {}
