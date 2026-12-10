class_name BattleEventPlayer
extends RefCounted
## Plays sim events as presentation, in order. Each event type maps to one handler
## (Callable(event) that may be a coroutine); events without a handler are skipped.
## New events get an animation by registering a handler, without touching callers.


var _handlers: Dictionary[StringName, Callable] = {}


func register(event_type: StringName, handler: Callable) -> BattleEventPlayer:
	_handlers[event_type] = handler
	return self


func has_handler(event_type: StringName) -> bool:
	return _handlers.has(event_type)


## Await it: `await player.play(result.events)`.
func play(events: Array[BattleEvent]) -> void:
	for event in events:
		var handler: Callable = _handlers.get(event.event_type(), Callable())
		if handler.is_valid():
			await handler.call(event)
