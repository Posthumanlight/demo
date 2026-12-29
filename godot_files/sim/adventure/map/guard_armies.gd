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
	chosen.assign(random.draw(fitting, types))
	chosen.sort_custom(func(a: StringName, b: StringName) -> bool:
		var power_a := rules.unit_power(a)
		var power_b := rules.unit_power(b)
		return power_a > power_b or (power_a == power_b and String(a) < String(b)))
	var out: Array[ArmyStack] = []
	for id in chosen:
		out.append(ArmyStack.create(id, rules.units_for(id, guard.strength / types)))
	return out


## How many different unit types, by the weights of the rows this strength allows.
static func _roll_types(def: GuardArmyDef, strength: int, random: MapGenRandom) -> int:
	var allowed := def.mixes.filter(func(mix: GuardMix) -> bool: return strength >= mix.min_strength)
	return allowed[random.pick(PackedInt32Array(allowed.map(func(mix: GuardMix) -> int: return mix.weight)))].types


## The unit types that make a stack of a reasonable size out of this strength, sorted by id; never empty: without any, the one
## that comes closest.
static func _fitting(rules: AdventureRules, strength: int) -> Array[StringName]:
	var def := rules.guard_armies
	var out: Array[StringName] = []
	var closest := &""
	var closest_miss := Vector2i.MAX
	for id in rules.unit_ids():
		var count := rules.units_for(id, strength)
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
