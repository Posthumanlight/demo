class_name RoundEndedEvent
extends BattleEvent
## Every actor of the round has had its turn (conditions-and-events.md §3 `round_ended`).

const TYPE := &"round_ended"

var round_number: int


func _init(p_round: int) -> void:
	round_number = p_round


static func from_dict(d: Dictionary) -> RoundEndedEvent:
	return RoundEndedEvent.new(int(d["round"]))


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"round": round_number}
