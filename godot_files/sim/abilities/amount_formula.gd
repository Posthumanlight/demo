class_name AmountFormula
extends Resource
## A data-driven integer amount: `flat + Σ stat(role) × percent / 100`, rounded down (abilities.md §6.1).

@export var flat: int = 0
@export var terms: Array[AmountTerm] = []


func validate(stats: StatRegistry, tags: TagRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	for t in terms:
		if t == null:
			errors.append("null amount term")
			continue
		errors.append_array(t.validate(stats, tags))
	return errors
