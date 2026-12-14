class_name AmountFormula
extends Resource
## A data-driven integer amount: `flat + Σ stat(role) × percent / 100`, rounded down (abilities.md §6.1).

@export var flat: int = 0
@export var terms: Array[AmountTerm] = []


## The amount for this use of the ability: flat + Σ each term, every term rounded down.
func evaluate(ctx: AbilityContext) -> int:
	var total := flat
	for t in terms:
		total += t.evaluate(ctx)
	return total


func validate(stats: StatRegistry, tags: TagRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	for t in terms:
		if t == null:
			errors.append("null amount term")
			continue
		errors.append_array(t.validate(stats, tags))
	return errors
