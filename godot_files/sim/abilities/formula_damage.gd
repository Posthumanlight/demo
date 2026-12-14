class_name FormulaDamage
extends DamageAmount
## A flat-based damage amount from an AmountFormula (no stack scaling; abilities.md §6.1).

@export var formula: AmountFormula


## A fixed amount (no stack scaling) from the user: `formula.evaluate`.
func request(ctx: AbilityContext, unit: BattleUnit) -> DamageRequest:
	return DamageRequest.from_formula(ctx.user, unit, formula.evaluate(ctx), ctx.ability)


func validate(stats: StatRegistry, tags: TagRegistry) -> PackedStringArray:
	if formula == null:
		return PackedStringArray(["formula damage needs a formula"])
	return formula.validate(stats, tags)
