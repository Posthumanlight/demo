class_name GuardArmies
extends RefCounted
## Which army a neutral guard is (docs/strategic design/neutrals.md §3). Worked out from the map's seed, the guard's id and its
## strength, always the same for the same content, so neither the map nor a match stores it: rules, texts and views ask here.

## Keeps these rolls apart from the map generator's, which start from the same seed.
const SALT := 0x47554152


## The stacks, the strongest unit type first. A guard with exact stacks keeps them as they are.
static func of(map: AdventureMapDef, rules: AdventureRules, guard: AdventureGuard) -> Array[ArmyStack]:
	if not guard.stacks.is_empty():
		return guard.stacks
	var random := MapGenRandom.new(map.seed ^ SALT, guard.id)
	var types := _roll_types(rules.guard_armies, guard.strength, random)
	var fitting := _fitting(rules, guard.strength / types)
	while fitting.size() < types:
		types -= 1
		fitting = _fitting(rules, guard.strength / types)
	var chosen: Array[StringName] = []
	for i in types:
		chosen.append(fitting.pop_at(random.roll(0, fitting.size() - 1)))
	chosen.sort_custom(func(a: StringName, b: StringName) -> bool:
		var power_a := rules.unit_power(a)
		var power_b := rules.unit_power(b)
		return power_a > power_b or (power_a == power_b and String(a) < String(b)))
	var out: Array[ArmyStack] = []
	for id in chosen:
		out.append(ArmyStack.create(id, _count(rules, id, guard.strength / types)))
	return out


## How many different unit types, by the weights of the rows this strength allows.
static func _roll_types(def: GuardArmyDef, strength: int, random: MapGenRandom) -> int:
	var allowed := def.mixes.filter(func(mix: GuardMix) -> bool: return strength >= mix.min_strength)
	var total := 0
	for mix: GuardMix in allowed:
		total += mix.weight
	var roll := random.roll(1, total)
	for mix: GuardMix in allowed:
		roll -= mix.weight
		if roll <= 0:
			return mix.types
	return 1


## The unit types that make a stack of a reasonable size out of this strength, sorted by id; never empty: without any, the one
## that comes closest.
static func _fitting(rules: AdventureRules, strength: int) -> Array[StringName]:
	var def := rules.guard_armies
	var out: Array[StringName] = []
	var closest := &""
	var closest_miss := Vector2i.MAX
	for id in rules.unit_ids():
		var count := _count(rules, id, strength)
		if count >= def.min_count and count <= def.max_count:
			out.append(id)
			continue
		# First how far the count is off, then how far the worth is.
		var miss := Vector2i(maxi(def.min_count - count, count - def.max_count), absi(count * rules.unit_power(id) - strength))
		if miss < closest_miss:
			closest = id
			closest_miss = miss
	if out.is_empty():
		out.append(closest)
	return out


## Rounded to the nearest, at least one creature.
static func _count(rules: AdventureRules, id: StringName, strength: int) -> int:
	var power := rules.unit_power(id)
	return clampi((strength + power / 2) / power, 1, ArmyStack.MAX_COUNT)
