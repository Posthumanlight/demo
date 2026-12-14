class_name AbilityOperation
extends Resource
## One verb of an active ability, applied to each affected target in order (abilities.md §6). Abstract:
## DealDamageOperation, ResurrectOperation, GrantExtraTurnOperation. AbilityService runs them.
## `ctx` is an AbilityContext and `unit` a BattleUnit, typed RefCounted because AbilityDef references this
## base and AbilityContext reaches AbilityDef: naming them here would make a script cycle (CLAUDE.md leak
## traps). The subclasses, which nothing in that graph references, cast them.


## Applies the operation to one affected unit; returns its events. Changes state only through
## `ctx.services` (damage only through DamageService.deal).
func apply(_ctx: RefCounted, _unit: RefCounted) -> Array[BattleEvent]:
	push_error("%s must override apply()" % get_script().resource_path)
	return []


## Can this operation act on `unit` (one of the affected units)? Called by AbilityService.validate for every
## affected unit before anything is paid, so a failure rejects the whole ability and changes nothing. Default:
## OK. Override only when acting on the unit would be pointless or illegal (e.g. resurrecting a full-HP
## stack); an operation that would just do nothing to some units of an area should not fail here.
## Pure: never changes the battle.
func check_target(_ctx: RefCounted, _unit: RefCounted) -> OrderResult:
	return OrderResult.ok()


## The damage this operation would deal to `unit` (DamageService.preview), or null if it deals none.
## Pure: never changes the battle.
func preview_damage(_ctx: RefCounted, _unit: RefCounted) -> DamagePreview:
	return null


## Errors in the operation's data, checked when the holder compiles. `stats` is the holder's catalog registry.
func validate(_stats: StatRegistry, _tags: TagRegistry) -> PackedStringArray:
	return PackedStringArray()
