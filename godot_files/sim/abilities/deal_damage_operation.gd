class_name DealDamageOperation
extends AbilityOperation
## Damages each affected stack through the damage pipeline (abilities.md §6, attacks-and-damage.md §4).

@export var amount: DamageAmount
@export var ignores_defence: bool = false


func validate(stats: StatRegistry, tags: TagRegistry) -> PackedStringArray:
	if amount == null:
		return PackedStringArray(["deal_damage needs an amount"])
	return amount.validate(stats, tags)
