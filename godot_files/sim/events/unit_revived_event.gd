class_name UnitRevivedEvent
extends BattleEvent
## A destroyed stack came back from its corpse at `anchor` with `count` creatures, `top_hp` on the top one
## (abilities.md §6, resurrect). It acts from the next round. Resurrecting a living stack reports
## unit_health_changed instead.

const TYPE := &"unit_revived"

var unit_id: int
var anchor: Vector2i
var count: int
var top_hp: int


func _init(p_unit_id: int, p_anchor: Vector2i, p_count: int, p_top_hp: int) -> void:
	unit_id = p_unit_id
	anchor = p_anchor
	count = p_count
	top_hp = p_top_hp


static func from_dict(d: Dictionary) -> UnitRevivedEvent:
	return new(int(d["unit"]), SimCodec.decode_cell(d["anchor"]), int(d["count"]), int(d["top_hp"]))


func event_type() -> StringName:
	return TYPE


func target_unit_id() -> int:
	return unit_id


func _payload() -> Dictionary:
	return {"unit": unit_id, "anchor": SimCodec.encode_cell(anchor), "count": count, "top_hp": top_hp}
