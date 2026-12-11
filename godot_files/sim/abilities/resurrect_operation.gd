class_name ResurrectOperation
extends AbilityOperation
## Adds HP that revives dead creatures, up to the stack's starting count; restores a destroyed stack from its
## corpse (abilities.md §6).

## The HP added.
@export var amount: AmountFormula


func validate(stats: StatRegistry, tags: TagRegistry) -> PackedStringArray:
	if amount == null:
		return PackedStringArray(["resurrect needs an amount"])
	return amount.validate(stats, tags)
