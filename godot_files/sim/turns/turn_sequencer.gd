class_name TurnSequencer
extends RefCounted
## Runs the battle's flow (docs/design/turn-order-and-actions.md §1–§5): rounds, turns, start-of-turn
## processing, end of turn and round, and the victory checks (objectives-and-victory.md §1).
## Stateless: everything it changes lives in BattleState (turns, outcome). Every method returns the
## events it caused, in order.

var _victory: VictoryRules
var _start_steps: Array[TurnStartStep] = []
var _battle_start_steps: Array[BattleStartStep] = []
var _round_end_steps: Array[RoundEndStep] = []


func _init(victory: VictoryRules) -> void:
	_victory = victory


## Start-of-turn steps run in registration order.
func register_start_step(step: TurnStartStep) -> TurnSequencer:
	_start_steps.append(step)
	return self


## Battle-start steps run in registration order, after battle_started.
func register_battle_start_step(step: BattleStartStep) -> TurnSequencer:
	_battle_start_steps.append(step)
	return self


## Round-end steps run in registration order, after round_ended.
func register_round_end_step(step: RoundEndStep) -> TurnSequencer:
	_round_end_steps.append(step)
	return self


## battle_started, the battle-start steps, then (unless the scenario is already decided) round 1 and its
## first turn.
func start_battle(state: BattleState) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = [BattleStartedEvent.new()]
	for step in _battle_start_steps:
		events.append_array(step.run(state))
	if not _decide(state, events):
		_start_round(state, 1, events)
	return events


## Opens the deployment phase (docs/design/deployment.md): the sides with a deploy zone and a living unit deploy in
## ascending order, the first one now. With no such side the battle starts at once.
func open_deployment(state: BattleState) -> Array[BattleEvent]:
	var sides := PackedInt32Array()
	for side in state.relations.side_ids():
		if state.deployment.zone_for(side) != null and state.side_in_battle(side):
			sides.append(side)
	sides.sort()
	if sides.is_empty():
		state.deployment.finish()
		return start_battle(state)
	state.deployment.open(sides)
	var events: Array[BattleEvent] = [DeploymentTurnStartedEvent.new(sides[0])]
	return events


## Called after every resolved action and after every batch of flow events has been through the trigger
## queue. During deployment it hands the phase on once the deploying side is Ready (and starts the battle after
## the last side). If the active actor has left the battle during its turn (from any cause: its own order's triggers,
## turn_started triggers; a commander whose side was wiped out), its turn ends at once and then victory is
## checked (turn-order-and-actions.md §4.1). Otherwise: victory is checked, then the turn ends if it ended.
## Idempotent: returns [] when nothing is due, so callers can repeat it until the flow settles.
func after_action(state: BattleState) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	if state.deployment.is_open():
		_advance_deployment(state, events)
		return events
	if not state.turns.has_started() or state.outcome != null:
		return events
	if state.actor(state.turns.active_id()) == null:
		_finish_turn(state, events)
		return events
	if not _decide(state, events) and state.turns.ended:
		_finish_turn(state, events)
	return events


## Once the deploying side is Ready: the next side deploys, or (after the last one) the battle starts.
func _advance_deployment(state: BattleState, events: Array[BattleEvent]) -> void:
	if not state.deployment.is_ready(state.deployment.current_side()):
		return
	var next := state.deployment.advance()
	if next != 0:
		events.append(DeploymentTurnStartedEvent.new(next))
	else:
		events.append_array(start_battle(state))


## The victory check between the stages of a multi-stage order (objectives-and-victory.md §1: e.g. the move of
## a move-then-attack crosses the VP cap). Returns battle_ended if this check decided the battle, else [].
## Nothing while the active actor is out of the battle: after_action ends its turn first (§4.1), then decides.
func check_victory(state: BattleState) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	if not state.turns.has_started() or state.outcome != null:
		return events
	if state.actor(state.turns.active_id()) == null:
		return events
	_decide(state, events)
	return events


## True (and battle_ended appended) if the battle is over.
func _decide(state: BattleState, events: Array[BattleEvent]) -> bool:
	if state.outcome != null:
		return true
	var outcome := _victory.evaluate(state)
	if outcome == null:
		return false
	state.outcome = outcome
	events.append(BattleEndedEvent.new(outcome.winner_sides, outcome.reason))
	return true


func _finish_turn(state: BattleState, events: Array[BattleEvent]) -> void:
	state.turns.ended = true
	events.append(TurnEndedEvent.new(state.turns.active_id()))
	if not _decide(state, events):
		_advance(state, events)


func _start_round(state: BattleState, round_number: int, events: Array[BattleEvent]) -> void:
	var side_order := TurnOrder.side_order_for_round(state.turns.base_side_order, round_number)
	var order := TurnOrder.build(TurnOrder.entries_for(state), side_order)
	state.turns.start_round(round_number, order)
	events.append(RoundStartedEvent.new(round_number, order))
	_advance(state, events)


## Starts the next turn of an actor still in the battle (dead units and commanders of wiped-out sides are
## skipped), or ends the round and starts the next one.
## Terminates: an empty or all-dead round is impossible while the battle is undecided (no living units = draw).
func _advance(state: BattleState, events: Array[BattleEvent]) -> void:
	var turns := state.turns
	var next := turns.index + 1
	while next < turns.order.size() and state.actor(turns.order[next]) == null:
		next += 1
	if next < turns.order.size():
		_start_turn(state, next, events)
		return
	events.append(RoundEndedEvent.new(turns.round_number))
	turns.round_over = true
	for step in _round_end_steps:
		events.append_array(step.run(state))
	if not _decide(state, events):
		_start_round(state, turns.round_number + 1, events)


func _start_turn(state: BattleState, index: int, events: Array[BattleEvent]) -> void:
	var actor_id: int = state.turns.order[index]
	var starting := state.actor(actor_id)
	state.turns.begin_turn(index, starting.actions_per_turn() if starting != null else 1)
	events.append(TurnStartedEvent.new(actor_id, state.turns.round_number))
	var actor := state.actor(actor_id)
	for step in _start_steps:
		events.append_array(step.run(state, actor))
		actor = state.actor(actor_id)
		if actor == null:
			break
	if actor == null:  # left the battle during start-of-turn processing: its turn ends at once
		_finish_turn(state, events)
