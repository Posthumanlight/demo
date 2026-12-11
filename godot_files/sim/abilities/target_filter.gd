class_name TargetFilter
extends Resource
## Which units an ability may target or affect (abilities.md §5): a relation to the user plus an optional
## tag query. OWN_SIDE is the user's own side only (not allies); FRIENDLY includes allies.

enum Relation { HOSTILE, FRIENDLY, OWN_SIDE, ANY }

@export var relation: Relation = Relation.HOSTILE
## Null = any tags.
@export var query: TagQuery


func validate(_stats: StatRegistry, tags: TagRegistry) -> PackedStringArray:
	if query == null:
		return PackedStringArray()
	return query.validate(tags)


## Does `unit` pass this filter for `user` (a unit or a commander)? Relations come from `state.relations`;
## the tag query reads the unit's effective tags.
func accepts(state: BattleState, user: BattleActor, unit: BattleUnit) -> bool:
	if unit == null:
		return false
	var related := false
	match relation:
		Relation.HOSTILE:
			related = state.relations.is_hostile(user.side, unit.side)
		Relation.FRIENDLY:
			related = state.relations.is_friendly(user.side, unit.side)
		Relation.OWN_SIDE:
			related = user.side == unit.side
		Relation.ANY:
			related = true
	return related and (query == null or query.matches(unit))
