class_name ResourcePool
extends RefCounted
## A current value capped by a stat, e.g. energy <= max_energy (docs/design/units-and-stats.md §5).

var def: PoolDef
var current: int


func _init(p_def: PoolDef, stats: StatBlock) -> void:
	def = p_def
	current = max_value(stats) if def.start_full else 0


func max_value(stats: StatBlock) -> int:
	return stats.value(def.max_stat)


func can_spend(amount: int) -> bool:
	return amount >= 0 and amount <= current


## Spends if possible; returns false (and changes nothing) otherwise.
func spend(amount: int) -> bool:
	if not can_spend(amount):
		return false
	current -= amount
	return true


## Adds up to the maximum; returns the amount actually gained.
func gain(amount: int, stats: StatBlock) -> int:
	var before := current
	current = clampi(current + maxi(amount, 0), current, maxi(max_value(stats), current))
	return current - before


## Start-of-turn regeneration; returns the amount gained.
func regen(stats: StatBlock) -> int:
	if def.regen_stat == &"":
		return 0
	return gain(stats.value(def.regen_stat), stats)


## The cap changed: a decrease clamps the current value; an increase leaves it.
func on_max_changed(_old_max: int, new_max: int) -> void:
	current = clampi(current, 0, maxi(new_max, 0))
