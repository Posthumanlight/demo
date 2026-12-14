class_name AmountTerm
extends Resource
## One term of an AmountFormula: `stat(role) × percent / 100` (abilities.md §6.1).

## Whose stat: `self` (the ability's user) or `source` (the same, in an active ability). Read through that
## actor's own catalog, so the stat is checked against the holder's catalog.
@export var role: StringName = ConditionContext.SELF
@export var stat: StringName
@export var percent: int = 100


## floor(stat(role) × percent / 100). Both roles are the ability's user in an active ability, read through
## its own registry (a stat missing from it reads 0).
func evaluate(ctx: AbilityContext) -> int:
	var holder := ctx.user
	if holder == null or not holder.stats.registry().has(stat):
		return 0
	return StatCalculator.floor_div(holder.stats.value(stat) * percent, 100)


func validate(stats: StatRegistry, _tags: TagRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	if role != ConditionContext.SELF and role != ConditionContext.SOURCE:
		errors.append("amount term uses unsupported role '%s'" % role)
	if not stats.has(stat):
		errors.append("amount term reads unknown stat '%s'" % stat)
	return errors
