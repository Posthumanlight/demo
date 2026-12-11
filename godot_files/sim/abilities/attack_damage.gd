class_name AttackDamage
extends DamageAmount
## Attack-scaled damage: the basic attack's own pipeline (`stat × count`, then the stat modifiers) at
## `percent` (abilities.md §6.1, attacks-and-damage.md §4.1).

@export var stat: StringName = StatIds.ATTACK
@export var percent: int = 100


func validate(stats: StatRegistry, _tags: TagRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	if not stats.has(stat):
		errors.append("attack damage reads unknown stat '%s'" % stat)
	if percent < 1:
		errors.append("attack damage percent must be at least 1")
	return errors
