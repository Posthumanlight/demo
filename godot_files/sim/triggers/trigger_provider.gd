class_name TriggerProvider
extends RefCounted
## A source of trigger rules (OCP: new sources plug in without changing the dispatcher). The battle's own
## rule list now (StateTriggerProvider); unit and effect abilities from data later.


## After-phase listeners for this event type, in this provider's order.
func listeners(_state: BattleState, _event_type: StringName) -> Array[TriggerListener]:
	return []


## Before-phase damage hooks, in this provider's order.
func hooks(_state: BattleState) -> Array[DamageHook]:
	return []
