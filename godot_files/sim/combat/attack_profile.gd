class_name AttackProfile
extends RefCounted
## What an attack is: reach, line-of-sight need, tags and how its damage is computed.
## Built by BasicAttack today; the ability system will build the same object from ability data.
## Also the `ability` role of the ConditionContext during the attack (conditions read its tags).

## Maximum footprint distance to the target, in tiles (a hard limit).
var reach: int
var is_melee: bool
var requires_line_of_sight: bool
var tags: Array[StringName] = []
## Stat of the attacker that gives the per-creature damage (scaled by the stack's count).
var damage_stat: StringName
## Percentage of that damage the attack deals (100 = full, 50 = a weaker area attack).
var damage_percent := 100
## Uses the turn's one action (turn-order-and-actions.md §3.1).
var consumes_action := true
## The turn ends right after the attack resolves.
var ends_turn := true


func _init(p_reach: int, p_is_melee: bool, p_requires_los: bool, p_tags: Array[StringName],
		p_damage_stat: StringName, p_damage_percent: int = 100) -> void:
	reach = p_reach
	is_melee = p_is_melee
	requires_line_of_sight = p_requires_los
	tags = p_tags.duplicate()
	damage_stat = p_damage_stat
	damage_percent = p_damage_percent


func has_tag(tag: StringName) -> bool:
	return tags.has(tag)
