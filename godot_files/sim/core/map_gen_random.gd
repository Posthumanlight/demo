class_name MapGenRandom
extends RefCounted
## The map generator's own seeded random generator (procedural-battle-maps.md §10), also used wherever something is worked out
## from a seed (guards' armies, AdventureState.random_for). It is seeded from
## `seed_for(seed, attempt)` and is separate from the battle's `state.random`: generating a map never changes
## battle rolls. All hashing is integer-only (SplitMix64 over wrapping int64).

const GOLDEN := -7046029254386353131 # 0x9E3779B97F4A7C15
const MIX_1 := -4658895280553007687 # 0xBF58476D1CE4E5B9
const MIX_2 := -7723592293110705685 # 0x94D049BB133111EB

## Number of values drawn so far (for tests and debugging).
var draws: int:
	get:
		return _draws

## The generator's seed (`seed_for(seed, attempt)`). Steps that need a hash of their own (noise) derive it from
## this without drawing.
var base_seed: int:
	get:
		return _base_seed

var _rng := RandomNumberGenerator.new()
var _draws := 0
var _base_seed := 0


func _init(p_seed: int = 0, p_attempt: int = 0) -> void:
	_base_seed = seed_for(p_seed, p_attempt)
	_rng.seed = _base_seed


## Seed of one generation attempt. Different attempts of one seed give unrelated generator seeds.
static func seed_for(p_seed: int, attempt: int) -> int:
	return mix64(mix64(p_seed + GOLDEN) + (attempt + 1) * GOLDEN)


## SplitMix64 finalizer. Logical shifts are emulated on top of the arithmetic `>>`, so the result does not
## depend on the sign of the intermediate value.
static func mix64(value: int) -> int:
	var z := value
	z = (z ^ _lsr(z, 30)) * MIX_1
	z = (z ^ _lsr(z, 27)) * MIX_2
	return z ^ _lsr(z, 31)


static func _lsr(value: int, bits: int) -> int:
	return (value >> bits) & ((1 << (64 - bits)) - 1)


## Uniform integer in [min_value, max_value], both inclusive.
func roll(min_value: int, max_value: int) -> int:
	_draws += 1
	return _rng.randi_range(min_value, max_value)


## True with the given percent probability (0 never, 100 always).
func chance(percent: int) -> bool:
	return roll(1, 100) <= percent


## Index of one of these weights, drawn in proportion to them. One roll; at least one weight must be positive.
func pick(weights: PackedInt32Array) -> int:
	var total := 0
	for weight in weights:
		total += weight
	var left := roll(1, total)
	for i in weights.size():
		left -= weights[i]
		if left <= 0:
			return i
	return weights.size() - 1


## Up to `count` different entries of a list, all equally likely, in the order drawn. The list itself stays as it is.
func draw(from: Array, count: int) -> Array:
	var pool := from.duplicate()
	var out := []
	while out.size() < count and not pool.is_empty():
		out.append(pool.pop_at(roll(0, pool.size() - 1)))
	return out
