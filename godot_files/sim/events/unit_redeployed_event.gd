class_name UnitRedeployedEvent
extends BattleEvent
## During deployment a unit was put from `from` to `to` inside its zone (docs/design/deployment.md). Not a move:
## no path, no capture.

const TYPE := &"unit_redeployed"

var unit_id: int
var from: Vector2i
var to: Vector2i


func _init(p_unit_id: int, p_from: Vector2i, p_to: Vector2i) -> void:
	unit_id = p_unit_id
	from = p_from
	to = p_to


static func from_dict(d: Dictionary) -> UnitRedeployedEvent:
	return new(int(d["unit"]), SimCodec.decode_cell(d["from"]), SimCodec.decode_cell(d["to"]))


func event_type() -> StringName:
	return TYPE


func source_unit_id() -> int:
	return unit_id


func _payload() -> Dictionary:
	return {"unit": unit_id, "from": SimCodec.encode_cell(from), "to": SimCodec.encode_cell(to)}
