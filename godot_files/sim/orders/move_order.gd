class_name MoveOrder
extends BattleOrder
## Move a unit along a full path of anchors (excluding its start) (§10).

const TYPE := &"move"

var unit_id: int
var path: Array[Vector2i] = []


func _init(p_unit_id: int, p_path: Array[Vector2i]) -> void:
	unit_id = p_unit_id
	path = p_path.duplicate()


static func from_dict(d: Dictionary) -> MoveOrder:
	return MoveOrder.new(int(d["unit"]), SimCodec.decode_path(d["path"]))


func actor_id() -> int:
	return unit_id


func order_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"unit": unit_id, "path": SimCodec.encode_path(path)}
