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


## The table brought up to date, id -> power: units that are gone are dropped, new ones get a starting value, and what was
## balanced by hand stays, unless `all` values are asked for anew.
static func filled(old: UnitPowerTable, units: Array[UnitType], stats: StatRegistry, all: bool) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for type in units:
		var kept := old.power_of(type.id)
		out[type.id] = kept if kept > 0 and not all else of(type, stats)
	return out


## The file's content, a unit per line, sorted.
static func to_text(powers: Dictionary[StringName, int]) -> String:
	var ids := powers.keys().map(func(id: StringName) -> String: return String(id))
	ids.sort()
	var lines := ids.map(func(id: String) -> String: return "\t\t\"%s\": %d" % [id, powers[StringName(id)]])
	return "{\n\t\"version\": %d,\n\t\"power\": {\n%s\n\t}\n}\n" % [UnitPowerTable.VERSION, ",\n".join(lines)]
