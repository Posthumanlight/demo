class_name CodeTriggerProvider
extends TriggerProvider
## Trigger rules registered from code (tests, scenario scripts, debugging), global or owned by a unit id.
## Registration order is the rules' sequence.

var _listeners: Array[TriggerListener] = []
var _hooks: Array[DamageHook] = []
var _next_sequence := 0


func add_listener(listener: TriggerListener) -> void:
	listener.sequence = _next_sequence
	_next_sequence += 1
	_listeners.append(listener)


func add_hook(hook: DamageHook) -> void:
	hook.sequence = _next_sequence
	_next_sequence += 1
	_hooks.append(hook)


func clear() -> void:
	_listeners.clear()
	_hooks.clear()


func listeners(_state: BattleState, event_type: StringName) -> Array[TriggerListener]:
	var out: Array[TriggerListener] = []
	for l in _listeners:
		if l.event_type == event_type:
			out.append(l)
	return out


func hooks(_state: BattleState) -> Array[DamageHook]:
	return _hooks.duplicate()
