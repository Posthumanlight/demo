class_name DamageCalculator
extends RefCounted
## The damage pipeline (docs/design/attacks-and-damage.md §4.2, §4.5), as pure math: no randomness and no
## state changes. Resolution (DamageService), previews and AI all use it, so they can't disagree.
##   1–2. base = (per-creature value + flat mods) × count, then percent/multiply mods (StatBlock.scaled_value)
##        × the request's percent
##   3.   crit: × crit_multiplier %
##   4.   defence: D = max(0, defence − armor_penetration); × K / (K + D)   (skipped by ignores_defence)
##   5.   × damage_taken %
##   6.   minimum 1 if base > 0 and damage_taken > 0 (protects the stat pipeline only)
##   before phase: every damage hook, in listener order (pure: they only edit the PendingDamage); a hook may
##        set any amount ≥ 0, so a full shield brings the damage to exactly 0
## Source stats are read with the source as `self`, target stats with the target as `self`; both see the
## whole interaction (source, target, ability), so conditional modifiers apply. Every step and contribution
## is recorded in the breakdown's trace.

## Defence constant K: D = K halves the damage. The single place to tune it.
const DEFENCE_K := 100


## `hooks`: before-phase damage hooks in order (DamageHookSource.hooks_for); `state` resolves hook owners.
static func compute(request: DamageRequest, critical: bool, hooks: Array[DamageHook] = [],
		state: BattleState = null) -> DamageBreakdown:
	var source := request.source
	var target := request.target
	var source_ctx := ConditionContext.new(source, source, target, request.ability, null, state)
	var target_ctx := ConditionContext.viewed_by(source_ctx, target)
	var b := DamageBreakdown.new()
	var trace := b.trace

	var origin := _ability_source(request)
	var scaled := request.flat_amount
	if scaled < 0:
		if source is BattleUnit:
			scaled = source.stats.scaled_value(request.base_stat, (source as BattleUnit).health.count, source_ctx, trace)
		else:
			push_error("non-flat damage needs a unit source")
			scaled = 0
	else:
		trace.add(&"flat", &"", origin, scaled, 0, scaled)
	b.base = maxi(0, StatCalculator.floor_div(scaled * request.percent, 100))
	if request.percent != 100:
		trace.add(&"ability_percent", &"", origin, request.percent, scaled, b.base)
	var dmg := b.base

	b.critical = critical
	if critical and _has_stat(source, StatIds.CRIT_MULTIPLIER):
		var multiplier := source.stats.value_in(StatIds.CRIT_MULTIPLIER, source_ctx, trace)
		var crit := StatCalculator.floor_div(dmg * multiplier, 100)
		trace.add(&"crit", &"", &"", multiplier, dmg, crit)
		dmg = crit
	b.after_crit = dmg

	if not request.ignores_defence:
		var defence := target.stats.value_in(StatIds.DEFENCE, target_ctx, trace)
		var penetration := 0
		if _has_stat(source, StatIds.ARMOR_PENETRATION):
			penetration = source.stats.value_in(StatIds.ARMOR_PENETRATION, source_ctx, trace)
		b.effective_defence = maxi(0, defence - penetration)
		var reduced := StatCalculator.floor_div(dmg * DEFENCE_K, DEFENCE_K + b.effective_defence)
		trace.add(&"defence", &"", &"", b.effective_defence, dmg, reduced)
		dmg = reduced
	b.after_defence = dmg

	b.damage_taken = target.stats.value_in(StatIds.DAMAGE_TAKEN, target_ctx, trace)
	var taken := StatCalculator.floor_div(dmg * b.damage_taken, 100)
	trace.add(&"taken", &"", &"", b.damage_taken, dmg, taken)
	dmg = taken
	b.after_taken = dmg

	if b.base > 0 and b.damage_taken > 0 and dmg < 1:
		trace.add(&"minimum", &"", &"", 1, dmg, 1)
		dmg = 1

	var pending := PendingDamage.new(request, dmg, trace)
	for hook in hooks:
		var context := TriggerContexts.for_damage(state, pending, hook.owner_id)
		if hook.condition == null or hook.condition.is_met(context):
			hook.adjust(pending, context)
	b.after_hooks = pending.amount
	b.cancelled = pending.cancelled
	b.amount = maxi(0, pending.amount)
	return b


## The source's chance to crit in this interaction, clamped to 0..100.
static func crit_chance(request: DamageRequest) -> int:
	var ctx := ConditionContext.new(request.source, request.source, request.target, request.ability)
	if not _has_stat(request.source, StatIds.CRIT_CHANCE):
		return 0
	return clampi(request.source.stats.value_in(StatIds.CRIT_CHANCE, ctx), 0, 100)


## The trace source of an ability's own steps (flat base, percent): `ability:<id>` for an AbilityDef, empty
## for the basic attack (its base comes from stat entries that name their own sources).
static func _ability_source(request: DamageRequest) -> StringName:
	var ability := request.ability as AbilityDef
	return ability.source_id() if ability != null else &""


## Commanders (and sourceless damage) lack some unit stats; those read as 0 (no crit, no penetration).
static func _has_stat(actor: BattleActor, id: StringName) -> bool:
	return actor != null and actor.stats.registry().has(id)


## Exact outcome with and without a crit (§4.4), hooks included. Never changes the target or the battle.
static func preview(request: DamageRequest, hooks: Array[DamageHook] = [], state: BattleState = null) -> DamagePreview:
	var p := DamagePreview.new()
	p.normal = compute(request, false, hooks, state)
	p.critical = compute(request, true, hooks, state)
	p.crit_chance = crit_chance(request)
	p.target_count = request.target.health.count
	var hp := request.target.stats.value(StatIds.HP)
	p.kills_normal = StackHealth.copy_of(request.target.health).take_damage(p.normal.amount, hp)
	p.kills_critical = StackHealth.copy_of(request.target.health).take_damage(p.critical.amount, hp)
	return p
