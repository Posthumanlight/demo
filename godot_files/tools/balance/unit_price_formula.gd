class_name UnitPriceFormula
extends RefCounted
## A starting value for a unit's price in gold, until it is balanced by hand (docs/strategic design/armies.md §2).

const GOLD_PER_POWER := 10


## Id -> price, for units with these powers.
static func starting(powers: Dictionary[StringName, int]) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for id in powers:
		out[id] = powers[id] * GOLD_PER_POWER
	return out
