class_name DamageAmount
extends Resource
## How much damage a deal_damage operation deals before the target's defence (abilities.md §6.1).
## Abstract: FormulaDamage (an amount formula), AttackDamage (the basic attack's pipeline at a percent).


## Errors in the amount's data, checked when the holder compiles. `stats` is the holder's catalog registry.
func validate(_stats: StatRegistry, _tags: TagRegistry) -> PackedStringArray:
	return PackedStringArray()
