class_name DamageRequest
extends RefCounted
## One application of damage from a source to a target: the input of the damage pipeline
## (docs/design/attacks-and-damage.md §4). Attacks build it with for_attack(); future abilities
## (`deal_damage` operation), triggers and area damage build it the same way.

## Any actor (unit or commander), or null for sourceless damage.
var source: BattleActor
var target: BattleUnit
## The ability or attack dealing the damage (the `ability` role in stat conditions), or null.
var ability: RefCounted
## Tags the damage carries (the ability's tags), for resistances and bonuses.
var tags: Array[StringName] = []
## Source stat giving the per-creature amount; scaled by the source's count (§4.1).
var base_stat: StringName = StatIds.ATTACK
## Share of the scaled amount dealt, in percent.
var percent := 100
## When >= 0, the base amount is this value instead of the source's scaled stat (no stack scaling;
## percent, defence, hooks and the rest still apply). Used by ability formulas (abilities.md).
var flat_amount := -1
## "True damage": skips the defence step.
var ignores_defence := false
## Where the source deals the damage from: its anchor, or the planned anchor of a move-then-attack preview
## (§4.4). Position-dependent damage rules (cover, flanking; future) read this, never `source.anchor`.
var source_anchor: Vector2i


func _init(p_source: BattleActor, p_target: BattleUnit) -> void:
	source = p_source
	target = p_target
	source_anchor = (p_source as BattleUnit).anchor if p_source is BattleUnit else Vector2i.ZERO


## `from_anchor`: where the attack is made from (default: where the attacker stands).
static func for_attack(attacker: BattleUnit, target_unit: BattleUnit, profile: AttackProfile,
		from_anchor: Vector2i = Reachability.NO_ANCHOR) -> DamageRequest:
	var r := DamageRequest.new(attacker, target_unit)
	if from_anchor != Reachability.NO_ANCHOR:
		r.source_anchor = from_anchor
	r.ability = profile
	r.tags = profile.tags.duplicate()
	r.base_stat = profile.damage_stat
	r.percent = profile.damage_percent
	return r


## Damage of a fixed `amount` from any actor (a commander skill, or an attack-scaled ability that
## resolved its own base). Crit and armour penetration apply only if the source has those stats.
static func from_formula(source_actor: BattleActor, target_unit: BattleUnit, amount: int,
		ability_ref: RefCounted) -> DamageRequest:
	var r := new(source_actor, target_unit)
	r.ability = ability_ref
	r.flat_amount = maxi(0, amount)
	return r
