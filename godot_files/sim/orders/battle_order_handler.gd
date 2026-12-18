class_name BattleOrderHandler
extends RefCounted
## Validates and applies one type of BattleOrder. Subclasses implement both methods.
## apply() must leave the state untouched when validation fails.
## An order that resolves in several steps (move, then attack) splits itself with stages(); validate() checks
## the whole order up front, and apply() only ever receives single-stage orders (BattleOrderProcessor runs
## the stages).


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


## The battle phase the order belongs to (OrderPhase): BattleEngine accepts it only in that phase.
func phase() -> StringName:
	return OrderPhase.BATTLE


## The single-stage orders this order resolves as, in order. Default: the order itself.
func stages(_state: BattleState, order: BattleOrder) -> Array[BattleOrder]:
	return [order]
