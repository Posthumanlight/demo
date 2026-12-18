class_name BattleOrderProcessor
extends RefCounted
## Dispatches orders to the handler registered for their type: a pure dispatcher with no turn rules.
## Game code submits orders through BattleEngine, which adds the turn checks around this.
## New order types are added by registering a handler.
## It owns the one stage loop: an order a handler splits into stages (move, then attack) is applied stage by
## stage; later stages are re-validated first, and one that became illegal (e.g. the attacker died on the way)
## stops the order with an order_interrupted event instead of failing it. A stage after which the battle is
## over (state.is_over(), decided by the after-stage callback's victory check) stops the order silently: the
## battle_ended is the last event.

var _handlers: Dictionary[StringName, BattleOrderHandler] = {}


func register(order_type: StringName, handler: BattleOrderHandler) -> BattleOrderProcessor:
	_handlers[order_type] = handler
	return self


## Validates the whole order (every stage, up front).
func validate(state: BattleState, order: BattleOrder) -> OrderResult:
	var handler := _handler_for(order)
	return handler.validate(state, order) if handler else _unsupported(order)


## Validates and, if valid, applies the order stage by stage. The state is unchanged on failure.
## `after_stage`: optional Callable(Array[BattleEvent]) -> Array[BattleEvent], run on each stage's events
## before the next stage is checked (BattleEngine passes the trigger queue, so a mine on the path fires
## before the attack). Returns every event in order.
func process(state: BattleState, order: BattleOrder, after_stage: Callable = Callable()) -> OrderResult:
	var check := validate(state, order)
	if not check.is_ok():
		return check
	var events: Array[BattleEvent] = []
	var stages := _handler_for(order).stages(state, order)
	for i in stages.size():
		var stage := stages[i]
		if i > 0:
			var still := validate(state, stage)
			if not still.is_ok():
				var interrupted: Array[BattleEvent] = [
					OrderInterruptedEvent.new(order.actor_id(), stage.order_type(), still.code, still.message)]
				events.append_array(_after(after_stage, interrupted))
				break
		var result := _handler_for(stage).apply(state, stage) if _handler_for(stage) else _unsupported(stage)
		if not result.is_ok():
			push_error("stage %d of a validated '%s' order failed: %s" % [i, order.order_type(), result.message])
			return result
		events.append_array(_after(after_stage, result.events))
		if state.is_over():
			break
	return OrderResult.ok(events)


## The phase the order's type belongs to (OrderPhase); BATTLE for unsupported orders.
func phase_of(order: BattleOrder) -> StringName:
	var handler := _handler_for(order)
	return handler.phase() if handler else OrderPhase.BATTLE


## What the order would use up of the active unit's turn (nothing for unsupported orders).
func turn_cost(state: BattleState, order: BattleOrder) -> TurnCost:
	var handler := _handler_for(order)
	return handler.turn_cost(state, order) if handler else TurnCost.new()


static func _after(after_stage: Callable, events: Array[BattleEvent]) -> Array[BattleEvent]:
	if not after_stage.is_valid():
		return events
	var out: Array[BattleEvent] = []
	out.assign(after_stage.call(events))
	return out


func _handler_for(order: BattleOrder) -> BattleOrderHandler:
	return _handlers.get(order.order_type())


func _unsupported(order: BattleOrder) -> OrderResult:
	return OrderResult.fail(OrderResult.Code.UNSUPPORTED_ORDER, "no handler for '%s'" % order.order_type())
