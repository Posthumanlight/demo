class_name TriggerRule
extends RefCounted
## What every reacting rule has in common (docs/design/conditions-and-events.md §4.2): an id for tracing,
## an owner (whose turn position orders it), an optional condition and a registration sequence.
## Subclasses: DamageHook (before phase, pure) and TriggerListener (after phase, may act).

## Owner id for global rules (unit ids start at 1); the same value as the rule specs use.
const NO_OWNER := TriggerRuleSpec.NO_OWNER

## Stable id, used as `cause` on the events the rule produces and in damage traces.
var id: StringName
var owner_id: int = NO_OWNER
## Null = always.
var condition: Condition
## Registration order within its provider (set by the provider).
var sequence := 0


func is_global() -> bool:
	return owner_id == NO_OWNER
