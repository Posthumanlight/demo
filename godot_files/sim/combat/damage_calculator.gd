class_name DamageCalculator
extends RefCounted
## The damage pipeline (docs/design/attacks-and-damage.md §4.2), as pure math: no randomness and no
## state changes. Resolution (DamageService), previews and AI all use it, so they can't disagree.
##   1–2. base = (per-creature value + flat mods) × count, then percent/multiply mods (StatBlock.scaled_value)
##        × the request's percent
##   3.   crit: × crit_multiplier %
##   4.   defense: D = max(0, defense − armor_penetration); × K / (K + D)   (skipped by ignores_defense)
##   5.   × damage_taken %
##   6.   minimum 1 if base > 0 and damage_taken > 0
## Source stats are read with the source as `self`, target stats with the target as `self`; both
## see the whole interaction (source, target, ability), so conditional modifiers apply.

## Defense constant K: D = K halves the damage. The single place to tune it.
const DEFENSE_K := 100


static func compute(request: DamageRequest, critical: bool) -> DamageBreakdown:
	var source := request.source
	var target := request.target
	var source_ctx := StatContext.new(source, source, target, request.ability)
	var target_ctx := StatContext.new(target, source, target, request.ability)
	var b := DamageBreakdown.new()

	var scaled := source.stats.scaled_value(request.base_stat, source.health.count, source_ctx)
	b.base = maxi(0, StatCalculator.floor_div(scaled * request.percent, 100))
	var dmg := b.base

	b.critical = critical
	if critical:
		dmg = StatCalculator.floor_div(dmg * source.stats.value_in(StatIds.CRIT_MULTIPLIER, source_ctx), 100)
	b.after_crit = dmg

	if not request.ignores_defense:
		b.effective_defense = maxi(0, target.stats.value_in(StatIds.DEFENSE, target_ctx)
			- source.stats.value_in(StatIds.ARMOR_PENETRATION, source_ctx))
		dmg = StatCalculator.floor_div(dmg * DEFENSE_K, DEFENSE_K + b.effective_defense)
	b.after_defense = dmg

	b.damage_taken = target.stats.value_in(StatIds.DAMAGE_TAKEN, target_ctx)
	dmg = StatCalculator.floor_div(dmg * b.damage_taken, 100)
	b.after_taken = dmg

	if b.base > 0 and b.damage_taken > 0 and dmg < 1:
		dmg = 1
	b.amount = maxi(0, dmg)
	return b


## The source's chance to crit in this interaction, clamped to 0..100.
static func crit_chance(request: DamageRequest) -> int:
	var ctx := StatContext.new(request.source, request.source, request.target, request.ability)
	return clampi(request.source.stats.value_in(StatIds.CRIT_CHANCE, ctx), 0, 100)


## Exact outcome with and without a crit (§4.4). Never changes the target.
static func preview(request: DamageRequest) -> DamagePreview:
	var p := DamagePreview.new()
	p.normal = compute(request, false)
	p.critical = compute(request, true)
	p.crit_chance = crit_chance(request)
	p.target_count = request.target.health.count
	var hp := request.target.stats.value(StatIds.HP)
	p.kills_normal = StackHealth.copy_of(request.target.health).take_damage(p.normal.amount, hp)
	p.kills_critical = StackHealth.copy_of(request.target.health).take_damage(p.critical.amount, hp)
	return p
