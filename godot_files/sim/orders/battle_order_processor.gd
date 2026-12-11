class_name BattleOrderProcessor
extends RefCounted
## Dispatches orders to the handler registered for their type: a pure dispatcher with no turn rules.
## Game code submits orders through BattleEngine, which adds the turn checks around this.
## New order types are added by registering a handler.

var _handlers: Dictionary[StringName, BattleOrderHandler] = {}


func register(order_type: StringName, handler: BattleOrderHandler) -> BattleOrderProcessor:
	_handlers[order_type] = handler
	return self


func validate(state: BattleState, order: BattleOrder) -> OrderResult:
	var handler := _handler_for(order)
	return handler.validate(state, order) if handler else _unsupported(order)


## Validates and, if valid, applies the order. The state is unchanged on failure.
func process(state: BattleState, order: BattleOrder) -> OrderResult:
	var handler := _handler_for(order)
	return handler.apply(state, order) if handler else _unsupported(order)


## What the order would use up of the active unit's turn (nothing for unsupported orders).
func turn_cost(state: BattleState, order: BattleOrder) -> TurnCost:
	var handler := _handler_for(order)
	return handler.turn_cost(state, order) if handler else TurnCost.new()


func _handler_for(order: BattleOrder) -> BattleOrderHandler:
	return _handlers.get(order.order_type())


func _unsupported(order: BattleOrder) -> OrderResult:
	return OrderResult.fail(OrderResult.Code.UNSUPPORTED_ORDER, "no handler for '%s'" % order.order_type())
