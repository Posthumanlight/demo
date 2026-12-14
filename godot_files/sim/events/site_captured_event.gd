class_name SiteCapturedEvent
extends BattleEvent
## A side took an objective site (objectives-and-victory.md §3.1): `unit_id`'s footprint covered the site's
## tile at the end of a move, on being revived, or at battle start. `previous_side` is the old owner
## (0 = nobody). Only fired when the owner changes.

const TYPE := &"site_captured"

var site_id: StringName
var side: int
var previous_side: int
var unit_id: int


func _init(p_site_id: StringName, p_side: int, p_previous_side: int, p_unit_id: int) -> void:
	site_id = p_site_id
	side = p_side
	previous_side = p_previous_side
	unit_id = p_unit_id


static func from_dict(d: Dictionary) -> SiteCapturedEvent:
	return new(StringName(String(d["site"])), int(d["side"]), int(d["previous_side"]), int(d["unit"]))


func event_type() -> StringName:
	return TYPE


func source_unit_id() -> int:
	return unit_id


func _payload() -> Dictionary:
	return {"site": String(site_id), "side": side, "previous_side": previous_side, "unit": unit_id}
