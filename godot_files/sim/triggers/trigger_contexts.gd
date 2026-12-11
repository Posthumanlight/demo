class_name TriggerContexts
extends RefCounted
## Builds the ConditionContext a trigger rule sees (docs/design/conditions-and-events.md §1): roles resolved
## from the event or the pending damage; ids of dead units resolve to their corpses.


## After phase: self = the listener's owner; source / target from the event; ability = the event's tags.
static func for_event(state: BattleState, event: BattleEvent, owner_id: int) -> ConditionContext:
	return ConditionContext.new(_unit(state, owner_id), _unit(state, event.source_unit_id()),
		_unit(state, event.target_unit_id()), TagSet.new(event.ability_tags()), event, state)


## Before phase (damage hooks): self = the hook's owner; source, target and ability from the damage request;
## event = the PendingDamage.
static func for_damage(state: BattleState, pending: PendingDamage, owner_id: int) -> ConditionContext:
	var request := pending.request
	return ConditionContext.new(_unit(state, owner_id), request.source, request.target, request.ability, pending,
		state)


## The living unit or the corpse with this id; null for no unit (or no state).
static func _unit(state: BattleState, id: int) -> BattleUnit:
	if state == null or id <= BattleEvent.NO_UNIT:
		return null
	var unit := state.unit(id)
	return unit if unit != null else state.corpse(id)
