class_name UnitMovedEvent
extends BattleEvent
## A unit moved from `from` through every anchor in `path`; the last one is where it stands now.

const TYPE := &"unit_moved"

var unit_id: int
var from: Vector2i
var path: Array[Vector2i] = []


func _init(p_unit_id: int, p_from: Vector2i, p_path: Array[Vector2i]) -> void:
	unit_id = p_unit_id
	from = p_from
	path = p_path.duplicate()


static func from_dict(d: Dictionary) -> UnitMovedEvent:
	return UnitMovedEvent.new(int(d["unit"]), SimCodec.decode_cell(d["from"]), SimCodec.decode_path(d["path"]))


func event_type() -> StringName:
	return TYPE


func source_unit_id() -> int:
	return unit_id


func _payload() -> Dictionary:
	return {"unit": unit_id, "from": SimCodec.encode_cell(from), "path": SimCodec.encode_path(path)}
