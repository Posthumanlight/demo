class_name UnitPoolChangedEvent
extends BattleEvent
## A unit's resource pool (e.g. energy) now holds `current` (state sync for the client).

const TYPE := &"unit_pool_changed"

var unit_id: int
var pool_id: StringName
var current: int


func _init(p_unit_id: int, p_pool_id: StringName, p_current: int) -> void:
	unit_id = p_unit_id
	pool_id = p_pool_id
	current = p_current


static func from_dict(d: Dictionary) -> UnitPoolChangedEvent:
	return UnitPoolChangedEvent.new(int(d["unit"]), StringName(d["pool"]), int(d["current"]))


func event_type() -> StringName:
	return TYPE


func target_unit_id() -> int:
	return unit_id


func _payload() -> Dictionary:
	return {"unit": unit_id, "pool": String(pool_id), "current": current}
