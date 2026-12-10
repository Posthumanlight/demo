class_name BattleRandom
extends RefCounted
## The one random generator of a battle (CLAUDE.md determinism rules). It belongs to the BattleState;
## nothing in sim/ or ai/ may use global randi()/randf(). Saved with the state as seed + PCG state,
## so a battle is reproducible from its initial state, seed and order log.

## Bump when the serialized shape changes.
const VERSION := 1

var initial_seed: int:
	get:
		return _seed
## Number of values drawn so far (for tests and debugging).
var draws: int:
	get:
		return _draws

var _rng := RandomNumberGenerator.new()
var _seed := 0
var _draws := 0


func _init(p_seed: int = 0) -> void:
	_seed = p_seed
	_rng.seed = p_seed


## Uniform integer in [min_value, max_value], both inclusive.
func roll(min_value: int, max_value: int) -> int:
	_draws += 1
	return _rng.randi_range(min_value, max_value)


## Uniform integer in 1..100, for percentage checks ("roll <= chance").
func roll_percent() -> int:
	return roll(1, 100)


## Seed and state are 64-bit, so they are stored as strings (JSON numbers are doubles and would lose bits).
func to_dict() -> Dictionary:
	return {"v": VERSION, "seed": str(_seed), "state": str(_rng.state), "draws": _draws}


static func from_dict(d: Dictionary) -> BattleRandom:
	var r := BattleRandom.new(String(d["seed"]).to_int())
	r._rng.state = String(d["state"]).to_int()
	r._draws = int(d["draws"])
	return r
