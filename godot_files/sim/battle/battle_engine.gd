class_name BattleEngine
extends RefCounted
## The single entry point for battle orders (client, server, AI, replays). It owns no rules: it
## orchestrates the turn guard (TurnState), the order's own rules (BattleOrderProcessor and its handlers)
## and the battle flow (TurnSequencer):
##   1. the battle has started and isn't over; the order's actor is the active actor (a unit or commander);
##   2. the handler validates the order;
##   3. the active actor can still pay the order's turn cost;
##   4. apply it stage by stage (BattleOrderProcessor; a move-then-attack has two stages), each stage's
##      events going through the trigger queue (TriggerDispatcher), then a victory check; a stage that decides
##      the battle stops the order there. Then pay the full cost (also when the order was interrupted or
##      stopped: the cost of an accepted order is always paid);
##   5. settle the flow: victory check and end of turn (the cost ended it, or the active actor left), whose
##      events go through the queue too, repeated until nothing more is due.
## Deployment orders (their handler's phase is OrderPhase.DEPLOYMENT, docs/design/deployment.md) skip steps 1 and 3:
## they are valid only while a side deploys, which their handler checks (DeploymentRules), and cost nothing.
## A rejected order leaves the state untouched. The engine knows no order types.

const Code = OrderResult.Code

var _processor: BattleOrderProcessor
var _sequencer: TurnSequencer
var _dispatcher: TriggerDispatcher


func _init(processor: BattleOrderProcessor, sequencer: TurnSequencer, dispatcher: TriggerDispatcher) -> void:
	_processor = processor
	_sequencer = sequencer
	_dispatcher = dispatcher


## Opens the battle (once): the deployment phase if the battle has deploy zones (round 1 starts after the last
## side's Ready), else round 1 at once. Returns the opening events (with whatever they triggered).
func start_battle(state: BattleState) -> Array[BattleEvent]:
	if state.turns.has_started() or state.deployment.is_open():
		return []
	if state.deployment.is_pending():
		return _settle(state, _sequencer.open_deployment(state))
	return _settle(state, _sequencer.start_battle(state))


func validate(state: BattleState, order: BattleOrder) -> OrderResult:
	if state.is_over():
		return OrderResult.fail(Code.BATTLE_OVER, "the battle is over")
	if _processor.phase_of(order) == OrderPhase.DEPLOYMENT:
		return _processor.validate(state, order)
	if not state.turns.has_started():
		return OrderResult.fail(Code.BATTLE_NOT_STARTED, "the battle has not started")
	if not state.turns.is_active(order.actor_id()):
		return OrderResult.fail(Code.NOT_ACTIVE_UNIT,
			"actor %d is not the active actor (%d)" % [order.actor_id(), state.turns.active_id()])
	var result := _processor.validate(state, order)
	if not result.is_ok():
		return result
	return state.turns.check_affordable(_processor.turn_cost(state, order))


func submit(state: BattleState, order: BattleOrder) -> OrderResult:
	var check := validate(state, order)
	if not check.is_ok():
		return check
	var cost := _processor.turn_cost(state, order)
	var result := _processor.process(state, order,
		func(stage_events: Array[BattleEvent]) -> Array[BattleEvent]: return _after_stage(state, stage_events))
	if not result.is_ok():
		return result
	state.turns.pay(cost)
	var events := result.events
	events.append_array(_settle(state, []))
	return OrderResult.ok(events)


## After each stage of an order: the stage's events go through the trigger queue, then victory is checked
## (TurnSequencer.check_victory), its battle_ended through the queue too. A decided battle stops the order's
## remaining stages (BattleOrderProcessor stops when state.is_over()).
func _after_stage(state: BattleState, stage_events: Array[BattleEvent]) -> Array[BattleEvent]:
	var out := _dispatcher.process(state, stage_events)
	out.append_array(_dispatcher.process(state, _sequencer.check_victory(state)))
	return out


## Runs `events` through the trigger queue, then the turn flow (TurnSequencer.after_action) until it has
## nothing more to do; every flow event goes through the queue too. Terminates: each pass either returns
## nothing or advances the turn. A dead stack comes back only inside an order (Resurrect), never in this
## loop, and TurnState.drop_pending keeps a revived stack out of the current round, so the round runs out.
func _settle(state: BattleState, events: Array[BattleEvent]) -> Array[BattleEvent]:
	var out := _dispatcher.process(state, events)
	var flow := _sequencer.after_action(state)
	while not flow.is_empty():
		out.append_array(_dispatcher.process(state, flow))
		flow = _sequencer.after_action(state)
	return out
