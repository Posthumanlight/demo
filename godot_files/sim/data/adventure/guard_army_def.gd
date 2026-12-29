class_name GuardArmyDef
extends Resource
## How a neutral guard's strength becomes an army (docs/strategic design/neutrals.md §3): data/adventure/guard_armies.tres. The
## choice itself is GuardArmies.

## A unit type fits a guard if this many creatures of it are worth the guard's strength.
@export var min_count := 5
@export var max_count := 40
@export var mixes: Array[GuardMix] = []


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if min_count < 1 or min_count > max_count:
		errors.append("guard armies: counts must be 1 <= min <= max, got %d and %d" % [min_count, max_count])
	for mix in mixes:
		if mix.types < 1 or mix.types > ArmyStack.MAX_STACKS:
			errors.append("guard armies: an army has 1 to %d unit types, not %d" % [ArmyStack.MAX_STACKS, mix.types])
		if mix.weight < 1:
			errors.append("guard armies: the weight of %d types must be >= 1" % mix.types)
	if not mixes.any(func(mix: GuardMix) -> bool: return mix.types == 1 and mix.min_strength <= 0):
		errors.append("guard armies: no row for one unit type at any strength")
	return errors
