class_name EndDayOrder
extends AdventureOrder
## The player has finished the day (docs/strategic design/map-turns-and-orders.md §2-§3).

const TYPE := &"end_day"


func _init(p_player: int) -> void:
	player = p_player


static func from_dict(d: Dictionary) -> EndDayOrder:
	return new(int(d["player"]))


func order_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"player": player}
