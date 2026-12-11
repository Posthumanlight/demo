class_name AttackOrder
extends BattleOrder
## A unit attacks a target with its basic attack (docs/design/attacks-and-damage.md §1).

const TYPE := &"attack"

var unit_id: int
var target_id: int


func _init(p_unit_id: int, p_target_id: int) -> void:
	unit_id = p_unit_id
	target_id = p_target_id


static func from_dict(d: Dictionary) -> AttackOrder:
	return AttackOrder.new(int(d["unit"]), int(d["target"]))


func actor_id() -> int:
	return unit_id


func order_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"unit": unit_id, "target": target_id}
