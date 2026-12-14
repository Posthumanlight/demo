class_name DamageAmount
extends Resource
## How much damage a deal_damage operation deals before the target's defence (abilities.md §6.1).
## Abstract: FormulaDamage (an amount formula), AttackDamage (the basic attack's pipeline at a percent).
## Only DealDamageOperation references this base, so it may name AbilityContext without a script cycle.


## The base request for `unit` (DealDamageOperation adds the ability, its tags and ignores_defence).
func request(_ctx: AbilityContext, _unit: BattleUnit) -> DamageRequest:
	push_error("%s must override request()" % get_script().resource_path)
	return null


## Errors in the amount's data, checked when the holder compiles. `stats` is the holder's catalog registry.
func validate(_stats: StatRegistry, _tags: TagRegistry) -> PackedStringArray:
	return PackedStringArray()
