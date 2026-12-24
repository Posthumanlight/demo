class_name AdventureOrderHandler
extends RefCounted
## The rules of one order type that changes the map. Registered on AdventureEngine, which also decides whose turn it is; the
## same handler runs a player's order on the private copy and again on the true map.


## Never changes the state.
func validate(_state: AdventureState, _order: AdventureOrder) -> AdventureOrderResult:
	push_error("%s must override validate()" % get_script().resource_path)
	assert(false)
	return null


## Expects an order that was just validated on this state.
func apply(_state: AdventureState, _order: AdventureOrder) -> Array[AdventureEvent]:
	push_error("%s must override apply()" % get_script().resource_path)
	assert(false)
	return []
