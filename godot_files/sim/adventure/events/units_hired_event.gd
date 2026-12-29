class_name UnitsHiredEvent
extends AdventureEvent
## A hero hired creatures at a camp; they are in its army.

const TYPE := &"units_hired"

var player: int
var hero_id: int
var object_id: int
var unit_id: StringName
var count: int


func _init(p_player: int, p_hero_id: int, p_object_id: int, p_unit_id: StringName, p_count: int) -> void:
	player = p_player
	hero_id = p_hero_id
	object_id = p_object_id
	unit_id = p_unit_id
	count = p_count


static func from_dict(d: Dictionary) -> UnitsHiredEvent:
	return new(int(d["player"]), int(d["hero"]), int(d["object"]), StringName(str(d["unit"])), int(d["count"]))


func event_type() -> StringName:
	return TYPE


## The camp: its stock is only as one player saw it if nobody else hires there on the same day.
func used_id() -> int:
	return object_id


func audience() -> int:
	return player


func _payload() -> Dictionary:
	return {"player": player, "hero": hero_id, "object": object_id, "unit": String(unit_id), "count": count}
