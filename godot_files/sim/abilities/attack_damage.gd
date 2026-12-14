class_name AttackDamage
extends DamageAmount
## Attack-scaled damage: the basic attack's own pipeline (`stat × count`, then the stat modifiers) at
## `percent` (abilities.md §6.1, attacks-and-damage.md §4.1).

@export var stat: StringName = StatIds.ATTACK
@export var percent: int = 100


## A unit user: the basic attack's request shape (`stat × count`, modifiers) at `percent`. A commander (no
## stack) deals its `stat` × percent as a fixed amount.
func request(ctx: AbilityContext, unit: BattleUnit) -> DamageRequest:
	var user := ctx.user
	if user is BattleUnit:
		var r := DamageRequest.new(user, unit)
		r.base_stat = stat
		r.percent = percent
		return r
	var flat := StatCalculator.floor_div(user.stats.value(stat) * percent, 100)
	return DamageRequest.from_formula(user, unit, flat, ctx.ability)


func validate(stats: StatRegistry, _tags: TagRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	if not stats.has(stat):
		errors.append("attack damage reads unknown stat '%s'" % stat)
	if percent < 1:
		errors.append("attack damage percent must be at least 1")
	return errors
