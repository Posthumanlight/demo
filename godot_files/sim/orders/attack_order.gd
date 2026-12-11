class_name AttackOrder
extends BattleOrder
## A unit attacks a target with its basic attack (docs/design/attacks-and-damage.md §1), optionally after
## moving along `path` first (§1.1: one order, validated whole, resolved in two stages).

const TYPE := &"attack"

var unit_id: int
var target_id: int
## Anchors to move through first (excluding the start), as in a MoveOrder; empty = attack in place.
var path: Array[Vector2i] = []


func _init(p_unit_id: int, p_target_id: int, p_path: Array[Vector2i] = []) -> void:
	unit_id = p_unit_id
	target_id = p_target_id
	path = p_path.duplicate()


static func from_dict(d: Dictionary) -> AttackOrder:
	return AttackOrder.new(int(d["unit"]), int(d["target"]), SimCodec.decode_path(d.get("path", [])))


func actor_id() -> int:
	return unit_id


func order_type() -> StringName:
	return TYPE


func has_path() -> bool:
	return not path.is_empty()


func _payload() -> Dictionary:
	var d := {"unit": unit_id, "target": target_id}
	if has_path():
		d["path"] = SimCodec.encode_path(path)
	return d
