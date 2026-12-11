class_name TriggerContexts
extends RefCounted
## Builds the ConditionContext a trigger rule sees (docs/design/conditions-and-events.md §1): roles resolved
## from the event or the pending damage. An id resolves to the actor in the battle with that id (a living
## unit or a commander, e.g. the source of a commander's turn events), else to a dead unit's corpse.


## After phase: self = the listener's owner; source / target from the event; ability = the event's tags.
static func for_event(state: BattleState, event: BattleEvent, owner_id: int) -> ConditionContext:
	return ConditionContext.new(_actor(state, owner_id), _actor(state, event.source_unit_id()),
		_actor(state, event.target_unit_id()), TagSet.new(event.ability_tags()), event, state)


## Before phase (damage hooks): self = the hook's owner; source, target and ability from the damage request;
## event = the PendingDamage.
static func for_damage(state: BattleState, pending: PendingDamage, owner_id: int) -> ConditionContext:
	var request := pending.request
	return ConditionContext.new(_actor(state, owner_id), request.source, request.target, request.ability, pending,
		state)


## The actor in the battle with this id, else the corpse with this id; null for neither (or no state).
static func _actor(state: BattleState, id: int) -> BattleActor:
	if state == null or id <= BattleEvent.NO_UNIT:
		return null
	var actor := state.actor(id)
	if actor != null:
		return actor
	return state.corpse(id)
