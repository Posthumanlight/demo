class_name TriggerRuleKind
extends RefCounted
## What one kind of trigger rule does (docs/design/conditions-and-events.md §4.6): builds the listeners and
## damage hooks for a TriggerRuleSpec of this kind. Stateless code, registered once on
## BattleServices.trigger_kinds and shared by every battle. The registry stamps id, owner and sequence on the
## built rules, so kinds only set what is specific to them (event type, condition, action).


## The rules for `spec`: TriggerListeners and/or DamageHooks.
func build(_spec: TriggerRuleSpec) -> Array[TriggerRule]:
	push_error("%s must override build()" % get_script().resource_path)
	assert(false)
	return []


## Errors in the spec's parameters (none by default).
func validate(_params: Dictionary) -> PackedStringArray:
	return PackedStringArray()
