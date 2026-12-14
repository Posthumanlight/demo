class_name ResurrectOperation
extends AbilityOperation
## Adds HP that revives dead creatures, up to the stack's starting count; restores a destroyed stack from its
## corpse (abilities.md §6).
##   living stack: StackHealth.resurrect, then unit_health_changed.
##   corpse:       back on the grid at BattleState.return_anchor (its old cells if free, else the nearest free
##                 anchor within CORPSE_RETURN_DISTANCE), with the HP given; its remaining turns this round are
##                 dropped (it acts from the next round); unit_revived, then unit_health_changed.
## UnitTargeting (allow_corpses) rejects a corpse with no return anchor, so apply always finds one.
## check_target rejects a living stack at full HP (all starting creatures, top one unhurt): the spec targets a
## living, *damaged* stack. A placeable corpse is always a valid target.

## The HP added.
@export var amount: AmountFormula


func check_target(ctx: RefCounted, unit: RefCounted) -> OrderResult:
	var c := ctx as AbilityContext
	var target := unit as BattleUnit
	if c.state.unit(target.id) != target:
		return OrderResult.ok()
	var health := target.health
	if health.count >= health.starting_count and health.top_hp >= target.stats.value(StatIds.HP):
		return OrderResult.fail(OrderResult.Code.INVALID_TARGET, "unit %d is at full health" % target.id)
	return OrderResult.ok()


func apply(ctx: RefCounted, unit: RefCounted) -> Array[BattleEvent]:
	var c := ctx as AbilityContext
	var target := unit as BattleUnit
	var hp := target.stats.value(StatIds.HP)
	var hp_added := amount.evaluate(c)
	var events: Array[BattleEvent] = []
	if c.state.corpse(target.id) == target:
		# A stack revived with no HP would be a living stack of 0 creatures: nothing happens instead.
		var anchor := c.state.return_anchor(target)
		if hp_added <= 0 or anchor == Reachability.NO_ANCHOR:
			return events
		c.state.revive_unit(target, anchor)
		target.health.resurrect(hp_added, hp)
		c.state.turns.drop_pending(target.id)
		events.append(UnitRevivedEvent.new(target.id, anchor, target.health.count, target.health.top_hp))
	elif c.state.unit(target.id) == target:
		target.health.resurrect(hp_added, hp)
	else:
		return events
	events.append(UnitHealthChangedEvent.of(target))
	return events


func validate(stats: StatRegistry, tags: TagRegistry) -> PackedStringArray:
	if amount == null:
		return PackedStringArray(["resurrect needs an amount"])
	var errors := amount.validate(stats, tags)
	# The HP must be positive whatever the caster's stats: a revived stack of 0 creatures can't exist.
	if amount.flat < 1:
		errors.append("resurrect flat amount must be at least 1, not %d" % amount.flat)
	for t in amount.terms:
		if t != null and t.percent < 0:
			errors.append("resurrect term percent must not be negative, not %d" % t.percent)
	return errors
