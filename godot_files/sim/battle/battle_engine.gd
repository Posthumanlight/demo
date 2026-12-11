class_name BattleEngine
extends RefCounted
## The single entry point for battle orders (client, server, AI, replays). It owns no rules: it
## orchestrates the turn guard (TurnState), the order's own rules (BattleOrderProcessor and its handlers)
## and the battle flow (TurnSequencer):
##   1. the battle has started and isn't over; the order's actor is the active unit;
##   2. the handler validates the order;
##   3. the active unit can still pay the order's turn cost;
##   4. apply and pay the cost; the events go through the trigger queue (TriggerDispatcher);
##   5. victory check and end of turn if the cost ended it; those events go through the queue too.
## A rejected order leaves the state untouched.

const Code = OrderResult.Code

var _processor: BattleOrderProcessor
var _sequencer: TurnSequencer
var _dispatcher: TriggerDispatcher


func _init(processor: BattleOrderProcessor, sequencer: TurnSequencer, dispatcher: TriggerDispatcher) -> void:
	_processor = processor
	_sequencer = sequencer
	_dispatcher = dispatcher


## Starts round 1 (once). Returns the opening events (with whatever they triggered).
func start_battle(state: BattleState) -> Array[BattleEvent]:
	if state.turns.has_started():
		return []
	return _dispatcher.process(state, _sequencer.start_battle(state))


func validate(state: BattleState, order: BattleOrder) -> OrderResult:
	if state.is_over():
		return OrderResult.fail(Code.BATTLE_OVER, "the battle is over")
	if not state.turns.has_started():
		return OrderResult.fail(Code.BATTLE_NOT_STARTED, "the battle has not started")
	if not state.turns.is_active(order.actor_id()):
		return OrderResult.fail(Code.NOT_ACTIVE_UNIT,
			"unit %d is not the active unit (%d)" % [order.actor_id(), state.turns.active_id()])
	var result := _processor.validate(state, order)
	if not result.is_ok():
		return result
	return state.turns.check_affordable(_processor.turn_cost(state, order))


func submit(state: BattleState, order: BattleOrder) -> OrderResult:
	var check := validate(state, order)
	if not check.is_ok():
		return check
	var cost := _processor.turn_cost(state, order)
	var result := _processor.process(state, order)
	if not result.is_ok():
		return result
	state.turns.pay(cost)
	var events := _dispatcher.process(state, result.events)
	events.append_array(_dispatcher.process(state, _sequencer.after_action(state)))
	return OrderResult.ok(events)
