class_name RedeployOrder
extends BattleOrder
## During deployment, puts one of the deploying side's units at another anchor inside its zone
## (docs/design/deployment.md). Free and repeatable.

const TYPE := &"redeploy"

var unit_id: int
var anchor: Vector2i


func _init(p_unit_id: int, p_anchor: Vector2i) -> void:
	unit_id = p_unit_id
	anchor = p_anchor


static func from_dict(d: Dictionary) -> RedeployOrder:
	return new(int(d["unit"]), SimCodec.decode_cell(d["anchor"]))


func actor_id() -> int:
	return unit_id


func order_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"unit": unit_id, "anchor": SimCodec.encode_cell(anchor)}
