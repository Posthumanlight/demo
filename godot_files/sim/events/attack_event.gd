class_name AttackEvent
extends BattleEvent
## A unit attacked another (conditions-and-events.md §3 `attack`). Damage follows as damage_dealt.

const TYPE := &"attack"

var attacker_id: int
var target_id: int
var is_melee: bool


func _init(p_attacker_id: int, p_target_id: int, p_is_melee: bool) -> void:
	attacker_id = p_attacker_id
	target_id = p_target_id
	is_melee = p_is_melee


static func from_dict(d: Dictionary) -> AttackEvent:
	return AttackEvent.new(int(d["attacker"]), int(d["target"]), bool(d["melee"]))


func event_type() -> StringName:
	return TYPE


func source_unit_id() -> int:
	return attacker_id


func target_unit_id() -> int:
	return target_id


func _payload() -> Dictionary:
	return {"attacker": attacker_id, "target": target_id, "melee": is_melee}
