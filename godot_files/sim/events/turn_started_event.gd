class_name TurnStartedEvent
extends BattleEvent
## An actor's turn began (conditions-and-events.md §3 `turn_started`). Start-of-turn events follow.

const TYPE := &"turn_started"

var actor_id: int
var round_number: int


func _init(p_actor_id: int, p_round: int) -> void:
	actor_id = p_actor_id
	round_number = p_round


static func from_dict(d: Dictionary) -> TurnStartedEvent:
	return TurnStartedEvent.new(int(d["actor"]), int(d["round"]))


func event_type() -> StringName:
	return TYPE


func source_unit_id() -> int:
	return actor_id


func _payload() -> Dictionary:
	return {"actor": actor_id, "round": round_number}
