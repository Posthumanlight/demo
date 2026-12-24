class_name EventPlayer
extends RefCounted
## Plays sim events (SimEvent of any family) as presentation, in order. Each event type maps to one handler
## (Callable(event) that may be a coroutine); events without a handler are skipped.
## New events get an animation by registering a handler, without touching callers.
## An EventGrouping may have some of them play side by side; what follows waits for all of those.


## Counts the lanes still playing.
class _Join:
	extends RefCounted
	signal finished
	var pending: int

	func _init(count: int) -> void:
		pending = count

	func leave() -> void:
		pending -= 1
		if pending == 0:
			finished.emit()


var _handlers: Dictionary[StringName, Callable] = {}
var _grouping: EventGrouping


func register(event_type: StringName, handler: Callable) -> EventPlayer:
	_handlers[event_type] = handler
	return self


## Which events play at the same time (null = none).
func group_with(grouping: EventGrouping) -> EventPlayer:
	_grouping = grouping
	return self


func has_handler(event_type: StringName) -> bool:
	return _handlers.has(event_type)


## Await it: `await player.play(result.events)`. `events` is an Array of SimEvent, typed to its family or not.
func play(events: Array) -> void:
	var index := 0
	while index < events.size():
		var lanes: Array = _grouping.lanes(events, index) if _grouping != null else []
		if lanes.is_empty():
			await _play_one(events[index])
			index += 1
			continue
		await _play_together(lanes)
		for lane: Array in lanes:
			index += lane.size()


func _play_one(event: SimEvent) -> void:
	var handler: Callable = _handlers.get(event.event_type(), Callable())
	if handler.is_valid():
		await handler.call(event)


func _play_together(lanes: Array) -> void:
	var join := _Join.new(lanes.size())
	for lane: Array in lanes:
		_play_lane(lane, join)  # not awaited: the lanes run side by side
	if join.pending > 0:
		await join.finished


func _play_lane(lane: Array, join: _Join) -> void:
	for event: SimEvent in lane:
		await _play_one(event)
	join.leave()
