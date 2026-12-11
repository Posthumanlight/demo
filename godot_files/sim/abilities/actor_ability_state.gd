class_name ActorAbilityState
extends RefCounted
## Per-actor ability bookkeeping (abilities.md §4): remaining cooldowns by ability id. Changed by
## CooldownCost.pay (start) and AbilityCooldownStep (tick at the start of the owner's turn).

var _cooldowns: Dictionary[StringName, int] = {}


## Owner turns still to start before the ability is usable again (0 = usable).
func cooldown(id: StringName) -> int:
	return _cooldowns.get(id, 0)


func start_cooldown(id: StringName, turns: int) -> void:
	if turns > 0:
		_cooldowns[id] = turns
	else:
		_cooldowns.erase(id)


## One owner turn has started: every cooldown counts down by one.
func tick() -> void:
	for id: StringName in _cooldowns.keys():
		var left: int = _cooldowns[id] - 1
		if left > 0:
			_cooldowns[id] = left
		else:
			_cooldowns.erase(id)


## Ability ids with a running cooldown, sorted (deterministic).
func cooling_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_cooldowns.keys())
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return ids
