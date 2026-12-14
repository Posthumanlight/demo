class_name DealDamageOperation
extends AbilityOperation
## Damages each affected stack through the damage pipeline (abilities.md §6, attacks-and-damage.md §4). The
## amount block builds the DamageRequest; the damage carries the ability (the `ability` condition role and
## the trace's source) and its tags. One request per affected stack.

@export var amount: DamageAmount
@export var ignores_defence: bool = false


func apply(ctx: RefCounted, unit: RefCounted) -> Array[BattleEvent]:
	var c := ctx as AbilityContext
	return c.services.damage.deal(c.state, request_for(c, unit as BattleUnit))


func preview_damage(ctx: RefCounted, unit: RefCounted) -> DamagePreview:
	var c := ctx as AbilityContext
	return c.services.damage.preview(c.state, request_for(c, unit as BattleUnit))


## The request for one affected unit (shared by apply and preview, so they can't disagree).
func request_for(ctx: AbilityContext, unit: BattleUnit) -> DamageRequest:
	var request := amount.request(ctx, unit)
	request.ability = ctx.ability
	request.tags = ctx.ability.tags.duplicate()
	request.ignores_defence = ignores_defence
	return request


func validate(stats: StatRegistry, tags: TagRegistry) -> PackedStringArray:
	if amount == null:
		return PackedStringArray(["deal_damage needs an amount"])
	return amount.validate(stats, tags)
