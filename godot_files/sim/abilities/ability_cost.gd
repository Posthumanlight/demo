class_name AbilityCost
extends Resource
## One cost component of an ability (abilities.md §4). Abstract: PoolCost, CooldownCost. All of an ability's
## components must be payable to use it, and all are paid together.
## Callers check every cost before paying any; pay is not transactional (AbilityService does this, so a
## rejected ability changes nothing).


## Errors in the cost's data, checked when the holder compiles. `stats` is the holder's catalog registry.
func validate(_stats: StatRegistry, _tags: TagRegistry) -> PackedStringArray:
	return PackedStringArray()


## Errors in what the cost draws from the side (side pools live in the commander catalog). Checked by the
## data-integrity tests: the holder compilers only have the holder's own catalog.
func validate_side_pools(_side_stats: StatRegistry) -> PackedStringArray:
	return PackedStringArray()


## What the cost draws from, e.g. "pool 'energy' (own)", or "" for nothing exclusive. An ability may list only
## one cost per key (AbilityDef validation): costs are checked one by one, so two on the same resource could
## both pass yet not both be payable.
func resource_key() -> String:
	return ""


## Can `user` pay this cost for `ability_id` right now? Fails with NOT_ENOUGH_RESOURCE or ON_COOLDOWN.
## `state` is a BattleState and `user` a BattleActor, typed RefCounted (and the ability by id) so this base,
## which AbilityDef references, stays out of a script cycle (CLAUDE.md leak traps); subclasses cast.
func check(_state: RefCounted, _user: RefCounted, _ability_id: StringName) -> OrderResult:
	return OrderResult.ok()


## Pays the cost (a successful `check` assumed); returns the events it caused.
func pay(_state: RefCounted, _user: RefCounted, _ability_id: StringName) -> Array[BattleEvent]:
	return []
