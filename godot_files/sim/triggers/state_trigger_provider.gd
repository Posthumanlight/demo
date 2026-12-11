class_name StateTriggerProvider
extends TriggerProvider
## Supplies the trigger rules stored in the battle itself (BattleState.triggers), built through the
## registered kinds (docs/design/conditions-and-events.md §4.6). Holds no per-battle data, so one
## BattleServices can serve any number of battles without their rules mixing.

var _kinds: TriggerRuleKinds


func _init(kinds: TriggerRuleKinds) -> void:
	_kinds = kinds


func listeners(state: BattleState, event_type: StringName) -> Array[TriggerListener]:
	var out: Array[TriggerListener] = []
	for spec in state.triggers.specs():
		for rule in _kinds.build(spec):
			var listener := rule as TriggerListener
			if listener != null and listener.event_type == event_type:
				out.append(listener)
	return out


func hooks(state: BattleState) -> Array[DamageHook]:
	var out: Array[DamageHook] = []
	for spec in state.triggers.specs():
		for rule in _kinds.build(spec):
			var hook := rule as DamageHook
			if hook != null:
				out.append(hook)
	return out
