class_name UnitHealthChangedEvent
extends BattleEvent
## A stack's health state is now `count` creatures with `top_hp` on the top one.

const TYPE := &"unit_health_changed"

var unit_id: int
var count: int
var top_hp: int


func _init(p_unit_id: int, p_count: int, p_top_hp: int) -> void:
	unit_id = p_unit_id
	count = p_count
	top_hp = p_top_hp


## The unit's current health as an event (every code path that changes health reports it this way).
static func of(unit: BattleUnit) -> UnitHealthChangedEvent:
	return UnitHealthChangedEvent.new(unit.id, unit.health.count, unit.health.top_hp)


static func from_dict(d: Dictionary) -> UnitHealthChangedEvent:
	return UnitHealthChangedEvent.new(int(d["unit"]), int(d["count"]), int(d["top_hp"]))


func event_type() -> StringName:
	return TYPE


func target_unit_id() -> int:
	return unit_id


func _payload() -> Dictionary:
	return {"unit": unit_id, "count": count, "top_hp": top_hp}
