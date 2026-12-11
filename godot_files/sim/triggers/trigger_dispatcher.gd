class_name TriggerDispatcher
extends RefCounted
## The event queue (docs/design/conditions-and-events.md §4.2): processes events FIFO; for each, runs every
## matching after-phase listener in order; the events an action causes are appended to the queue with
## cause = the listener's id and depth = the event's depth + 1. A listener whose events would exceed
## CHAIN_LIMIT is skipped and a trigger_skipped event records it. Returns every event in resolution order.

const CHAIN_LIMIT := 8

var _registry: TriggerRegistry
var _services: TriggerServices


func _init(registry: TriggerRegistry, services: TriggerServices) -> void:
	_registry = registry
	_services = services


func process(state: BattleState, events: Array[BattleEvent]) -> Array[BattleEvent]:
	var queue: Array[BattleEvent] = []
	queue.append_array(events)
	var head := 0
	while head < queue.size():
		var event := queue[head]
		head += 1
		if event is TriggerSkippedEvent:
			continue
		for listener in _registry.listeners_for(state, event):
			var context := TriggerContexts.for_event(state, event, listener.owner_id)
			if listener.condition != null and not listener.condition.is_met(context):
				continue
			var depth := event.depth + 1
			if depth > CHAIN_LIMIT:
				queue.append(_stamped(TriggerSkippedEvent.new(listener.id, depth), listener.id, depth))
				continue
			for produced in listener.action.run(state, context, _services):
				queue.append(_stamped(produced, listener.id, depth))
	return queue


static func _stamped(event: BattleEvent, cause: StringName, depth: int) -> BattleEvent:
	event.cause = cause
	event.depth = depth
	return event
