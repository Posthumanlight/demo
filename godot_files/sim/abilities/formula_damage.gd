class_name FormulaDamage
extends DamageAmount
## A flat-based damage amount from an AmountFormula (no stack scaling; abilities.md §6.1).

@export var formula: AmountFormula


func validate(stats: StatRegistry, tags: TagRegistry) -> PackedStringArray:
	if formula == null:
		return PackedStringArray(["formula damage needs a formula"])
	return formula.validate(stats, tags)
