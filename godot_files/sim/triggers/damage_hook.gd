class_name DamageHook
extends TriggerRule
## A before-phase damage rule (docs/design/conditions-and-events.md §4.5; attacks-and-damage.md §4.5):
## runs after the damage pipeline, before HP is removed, and may change or cancel the pending amount.
## Must be pure: it only edits `pending` (never battle state, never randomness), so the damage preview can
## run it too. Side effects belong to after-phase TriggerListeners.
## Context roles: self = owner (null for global hooks), source, target, ability, event = the PendingDamage.


func adjust(_pending: PendingDamage, _context: ConditionContext) -> void:
	push_error("%s must override adjust()" % get_script().resource_path)
	assert(false)
