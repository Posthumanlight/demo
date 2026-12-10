class_name DamageRequest
extends RefCounted
## One application of damage from a source to a target: the input of the damage pipeline
## (docs/design/attacks-and-damage.md §4). Attacks build it with for_attack(); future abilities
## (`deal_damage` operation), triggers and area damage build it the same way.

var source: BattleUnit
var target: BattleUnit
## The ability or attack dealing the damage (the `ability` role in stat conditions), or null.
var ability: RefCounted
## Tags the damage carries (the ability's tags), for resistances and bonuses.
var tags: Array[StringName] = []
## Source stat giving the per-creature amount; scaled by the source's count (§4.1).
var base_stat: StringName = StatIds.ATTACK
## Share of the scaled amount dealt, in percent.
var percent := 100
## "True damage": skips the defense step.
var ignores_defense := false


func _init(p_source: BattleUnit, p_target: BattleUnit) -> void:
	source = p_source
	target = p_target


static func for_attack(attacker: BattleUnit, target_unit: BattleUnit, profile: AttackProfile) -> DamageRequest:
	var r := DamageRequest.new(attacker, target_unit)
	r.ability = profile
	r.tags = profile.tags.duplicate()
	r.base_stat = profile.damage_stat
	r.percent = profile.damage_percent
	return r
