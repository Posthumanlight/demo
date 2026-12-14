class_name ObjectiveTriggerProvider
extends TriggerProvider
## The objective reactions to battle events (objectives-and-victory.md §3), as global after-phase listeners
## (owner NO_OWNER, so they run after every owned listener of the event):
##   - capture: on unit_moved (the unit's final anchor) and unit_revived, the unit captures the sites under it;
##   - missions: on every event type some active mission's objective reacts_to(), ObjectiveService.on_event
##     lets those missions score.
## Both are global and from this provider, so TriggerRegistry orders them by `sequence`: capture first, so a
## mission sees the sites as they are after the move. Nothing at all in a battle without objective play.
## Holds no per-battle data (the listeners are stateless and shared by every battle).

const CAPTURE_ID := &"objectives:capture"
const MISSIONS_ID := &"objectives:missions"
const _CAPTURE_SEQUENCE := 0
const _MISSIONS_SEQUENCE := 1

var _service: ObjectiveService
## Event type -> its capture listener (built once).
var _capture: Dictionary[StringName, TriggerListener] = {}
## Event type -> its mission listener (built on first use).
var _missions: Dictionary[StringName, TriggerListener] = {}
var _missions_action: MissionsAction


func _init(service: ObjectiveService) -> void:
	_service = service
	var action := CaptureAction.new(service)
	for event_type: StringName in [UnitMovedEvent.TYPE, UnitRevivedEvent.TYPE]:
		_capture[event_type] = _listener(CAPTURE_ID, event_type, action, _CAPTURE_SEQUENCE)
	_missions_action = MissionsAction.new(service)


func listeners(state: BattleState, event_type: StringName) -> Array[TriggerListener]:
	var out: Array[TriggerListener] = []
	if not state.objectives.has_vp_play():
		return out
	if _capture.has(event_type):
		out.append(_capture[event_type])
	if _service.reacts_to(state, event_type):
		if not _missions.has(event_type):
			_missions[event_type] = _listener(MISSIONS_ID, event_type, _missions_action, _MISSIONS_SEQUENCE)
		out.append(_missions[event_type])
	return out


static func _listener(id: StringName, event_type: StringName, action: TriggerAction, sequence: int) -> TriggerListener:
	var listener := TriggerListener.new(id, event_type, action)
	listener.sequence = sequence
	return listener


## Captures the sites under the event's unit (unit_moved: the mover; unit_revived: the revived stack). A unit
## no longer on the grid by the time the listener runs (killed by an earlier trigger) captures nothing.
class CaptureAction:
	extends TriggerAction

	var _service: ObjectiveService

	func _init(service: ObjectiveService) -> void:
		_service = service

	func run(state: BattleState, context: ConditionContext, _services: TriggerServices) -> Array[BattleEvent]:
		var unit := state.unit(_unit_id(context.event))
		if unit == null:
			return []
		return _service.capture_under(state, unit)

	static func _unit_id(event: Object) -> int:
		if event is UnitMovedEvent:
			return (event as UnitMovedEvent).unit_id
		if event is UnitRevivedEvent:
			return (event as UnitRevivedEvent).unit_id
		return BattleEvent.NO_UNIT


## Lets the active missions that react to the event score for it (ObjectiveService.on_event).
class MissionsAction:
	extends TriggerAction

	var _service: ObjectiveService

	func _init(service: ObjectiveService) -> void:
		_service = service

	func run(state: BattleState, context: ConditionContext, _services: TriggerServices) -> Array[BattleEvent]:
		var event := context.event as BattleEvent
		if event == null:
			return []
		return _service.on_event(state, event)
