class_name TurnEndedEvent
extends BattleEvent
## An actor's turn ended (conditions-and-events.md §3 `turn_ended`).

const TYPE := &"turn_ended"

var actor_id: int


func _init(p_actor_id: int) -> void:
	actor_id = p_actor_id


static func from_dict(d: Dictionary) -> TurnEndedEvent:
	return TurnEndedEvent.new(int(d["actor"]))


func event_type() -> StringName:
	return TYPE


func source_unit_id() -> int:
	return actor_id


func _payload() -> Dictionary:
	return {"actor": actor_id}
