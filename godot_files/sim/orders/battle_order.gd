class_name BattleOrder
extends SimOrder
## Base of everything a player or AI can ask the battle to do.
## Orders are plain data; validation and effects live in a BattleOrderHandler
## registered for the order's type (see BattleOrderProcessor).

## Bump when the serialized shape of any order changes.
const VERSION := 1


func version() -> int:
	return VERSION


## The actor (unit or commander) that issues the order; it must be the active actor. Subclasses must
## override.
func actor_id() -> int:
	push_error("%s must override actor_id()" % get_script().resource_path)
	assert(false)
	return -1
