class_name UnitPowerFormula
extends RefCounted
## A starting value for a unit's power, until it is balanced by hand (docs/strategic design/neutrals.md §2): the square root of
## toughness x damage. Two armies whose creatures add up to the same power are then about equally strong. Range, speed and
## abilities don't count.


static func of(type: UnitType, stats: StatRegistry) -> int:
	var base := func(id: StringName) -> int: return type.base_stats[stats.index_of(id)]
	var toughness: float = base.call(StatIds.HP) * (1.0 + base.call(StatIds.DEFENCE) / float(DamageCalculator.DEFENCE_K))
	var crit_bonus: float = base.call(StatIds.CRIT_CHANCE) / 100.0 * (base.call(StatIds.CRIT_MULTIPLIER) - 100) / 100.0
	var damage: float = base.call(StatIds.ATTACK) * (1.0 + crit_bonus)
	return maxi(1, floori(sqrt(toughness * damage)))


## Id -> starting value, for all these units.
static func starting(units: Array[UnitType], stats: StatRegistry) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for type in units:
		out[type.id] = of(type, stats)
	return out
