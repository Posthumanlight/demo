class_name StatCalculator
extends RefCounted
## The only implementation of the modifier pipeline (docs/design/units-and-stats.md §3.1):
##   base -> + adds -> x (100 + sum of percents)% -> each multiply in order -> last set -> clamp
## Integer math; every division floors (toward minus infinity). `mods` must be sorted by order.
## An optional ValueTrace records every contribution with its modifier's source (attacks-and-damage.md §4.5).

const Kind := StatModifier.Kind


static func evaluate(base: int, mods: Array[StatModifier], def: StatDef, trace: ValueTrace = null) -> int:
	if not def.modifiable:
		return base
	var value := _pipeline(base, 1, mods, def.id, trace, false)
	var clamped := def.clamp_value(value)
	if trace != null and clamped != value:
		trace.add(&"clamp", def.id, &"", 0, value, clamped)
	return clamped


## Stack-scaled value for damage (attacks-and-damage.md §4.1): the per-creature value plus flat
## modifiers is multiplied by `count` before percentages, so small bonuses survive rounding.
## A SET replaces the per-creature value. No clamp (the stat range is per creature).
static func evaluate_scaled(per_creature_base: int, count: int, mods: Array[StatModifier], def: StatDef,
		trace: ValueTrace = null) -> int:
	if not def.modifiable:
		if trace != null:
			trace.add(&"base", def.id, &"", count, per_creature_base, per_creature_base * count)
		return per_creature_base * count
	return _pipeline(per_creature_base, count, mods, def.id, trace, true)


static func _pipeline(base: int, count: int, mods: Array[StatModifier], stat: StringName, trace: ValueTrace,
		record_base: bool) -> int:
	if trace != null and record_base:
		trace.add(&"base", stat, &"", count, base, base * count)
	var flat := base
	for m in mods:
		if m.kind == Kind.ADD:
			if trace != null:
				trace.add(&"add", stat, m.source, m.value, flat * count, (flat + m.value) * count)
			flat += m.value
	var scaled := flat * count
	var percent := 0
	for m in mods:
		if m.kind == Kind.PERCENT:
			if trace != null:
				trace.add(&"percent", stat, m.source, m.value, floor_div(scaled * (100 + percent), 100),
					floor_div(scaled * (100 + percent + m.value), 100))
			percent += m.value
	var value := floor_div(scaled * (100 + percent), 100)
	for m in mods:
		if m.kind == Kind.MULTIPLY:
			var next := floor_div(value * m.value, 100)
			if trace != null:
				trace.add(&"multiply", stat, m.source, m.value, value, next)
			value = next
	for m in mods:
		if m.kind == Kind.SET:
			var next := m.value * count  # later sets (higher order) overwrite earlier ones
			if trace != null:
				trace.add(&"set", stat, m.source, m.value, value, next)
			value = next
	return value


## Integer division rounding toward minus infinity (GDScript's / truncates toward zero).
static func floor_div(a: int, b: int) -> int:
	var q := a / b
	if (a % b != 0) and ((a < 0) != (b < 0)):
		q -= 1
	return q
