class_name ArmyFixtures
extends RefCounted
## Units, powers and armies made up for tests: nothing here changes when the shipped powers are balanced (test-only).

## About the first four shipped units.
const POWERS := {"weak": 8, "fair": 10, "strong": 26, "mighty": 41}


## The shipped adventure rules with these units (id -> power; a creature costs ten times that) in place of the shipped ones, and
## these rows
## ([types, weight, min_strength]) in place of the shipped mixes.
static func rules(powers: Dictionary = POWERS, rows: Array = []) -> AdventureRules:
	var made := AdventureRules.create(content(powers, rows))
	assert(made.is_ok(), str(made.errors))
	return made.value


static func content(powers: Dictionary = POWERS, rows: Array = []) -> AdventureContent:
	var out := AdventureContent.load_from(AdventureRules.ROOT)
	out.units.clear()
	for id: String in powers:
		out.units.append(UnitDef.create(StringName(id), {StatIds.HP: 10}))
	out.unit_power_json = JSON.stringify({"version": 1, "power": powers})
	var prices := {}
	for id: String in powers:
		prices[id] = powers[id] * 10
	out.unit_price_json = JSON.stringify({"version": 1, "gold": prices})
	if not rows.is_empty():
		out.guard_armies = GuardArmyDef.new()
		for row: Array in rows:
			out.guard_armies.mixes.append(mix(row[0], row[1], row[2]))
	return out


static func mix(types: int, weight: int, min_strength: int) -> GuardMix:
	var out := GuardMix.new()
	out.types = types
	out.weight = weight
	out.min_strength = min_strength
	return out


static func guard(id: int, strength: int) -> AdventureGuard:
	var out := AdventureGuard.new()
	out.id = id
	out.strength = strength
	return out


## Makes a guard an exact army, [unit id, count] each.
static func set_army(of_guard: AdventureGuard, stacks: Array) -> void:
	of_guard.stacks.clear()
	for stack: Array in stacks:
		of_guard.stacks.append(ArmyStack.create(stack[0], stack[1]))
