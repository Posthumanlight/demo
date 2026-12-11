class_name BattleOrderHandler
extends RefCounted
## Validates and applies one type of BattleOrder. Subclasses implement both methods.
## apply() must leave the state untouched when validation fails.


func validate(_state: BattleState, _order: BattleOrder) -> OrderResult:
	push_error("%s must override validate()" % get_script().resource_path)
	assert(false)
	return null


func apply(_state: BattleState, _order: BattleOrder) -> OrderResult:
	push_error("%s must override apply()" % get_script().resource_path)
	assert(false)
	return null


## What the order uses up of the active unit's turn (checked and paid by BattleEngine). Default: nothing.
func turn_cost(_state: BattleState, _order: BattleOrder) -> TurnCost:
	return TurnCost.new()
