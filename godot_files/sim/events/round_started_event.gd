class_name RoundStartedEvent
extends BattleEvent
## A round began with this actor order (conditions-and-events.md §3 `round_started`).

const TYPE := &"round_started"

var round_number: int
var order: Array[int] = []


func _init(p_round: int, p_order: Array[int]) -> void:
	round_number = p_round
	order = p_order.duplicate()


static func from_dict(d: Dictionary) -> RoundStartedEvent:
	var ids: Array[int] = []
	for id in d["order"]:
		ids.append(int(id))
	return RoundStartedEvent.new(int(d["round"]), ids)


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"round": round_number, "order": order.duplicate()}
