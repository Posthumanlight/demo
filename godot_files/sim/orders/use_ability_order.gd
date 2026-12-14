class_name UseAbilityOrder
extends BattleOrder
## An actor (unit or commander) uses one of its active abilities on a target (docs/design/abilities.md §3.1).
## Validation and resolution live in AbilityService (UseAbilityHandler delegates to it).

const TYPE := &"use_ability"

## The acting unit or commander.
var actor: int
var ability_id: StringName
## A unit or a cell; null only for malformed input (rejected as INVALID_TARGET).
var target: AbilityTarget


func _init(p_actor: int, p_ability_id: StringName, p_target: AbilityTarget) -> void:
	actor = p_actor
	ability_id = p_ability_id
	target = p_target


static func from_dict(d: Dictionary) -> UseAbilityOrder:
	var t: AbilityTarget = null
	if d.get("target") is Dictionary:
		t = AbilityTarget.from_dict(d["target"])
	return new(int(d["actor"]), StringName(str(d["ability"])), t)


func actor_id() -> int:
	return actor


func order_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"actor": actor, "ability": String(ability_id), "target": target.to_dict() if target else {}}
