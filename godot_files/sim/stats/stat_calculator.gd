class_name StatCalculator
extends RefCounted
## The only implementation of the modifier pipeline (docs/design/units-and-stats.md §3.1):
##   base -> + adds -> x (100 + sum of percents)% -> each multiply in order -> last set -> clamp
## Integer math; every division floors (toward minus infinity). `mods` must be sorted by order.

const Kind := StatModifier.Kind


static func evaluate(base: int, mods: Array[StatModifier], def: StatDef) -> int:
	if not def.modifiable:
		return base
	var value := _pipeline(base, 1, mods)
	return def.clamp_value(value)


## Stack-scaled value for damage (attacks-and-damage.md §4.1): the per-creature value plus flat
## modifiers is multiplied by `count` before percentages, so small bonuses survive rounding.
## A SET replaces the per-creature value. No clamp (the stat range is per creature).
static func evaluate_scaled(per_creature_base: int, count: int, mods: Array[StatModifier], def: StatDef) -> int:
	if not def.modifiable:
		return per_creature_base * count
	return _pipeline(per_creature_base, count, mods)


static func _pipeline(base: int, count: int, mods: Array[StatModifier]) -> int:
	var flat := base
	var percent := 0
	for m in mods:
		if m.kind == Kind.ADD:
			flat += m.value
		elif m.kind == Kind.PERCENT:
			percent += m.value
	var value := floor_div(flat * count * (100 + percent), 100)
	for m in mods:
		if m.kind == Kind.MULTIPLY:
			value = floor_div(value * m.value, 100)
	for m in mods:
		if m.kind == Kind.SET:
			value = m.value * count  # later sets (higher order) overwrite earlier ones
	return value


## Integer division rounding toward minus infinity (GDScript's / truncates toward zero).
static func floor_div(a: int, b: int) -> int:
	var q := a / b
	if (a % b != 0) and ((a < 0) != (b < 0)):
		q -= 1
	return q
