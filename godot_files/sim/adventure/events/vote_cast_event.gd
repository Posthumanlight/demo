class_name VoteCastEvent
extends AdventureEvent
## A player wants simultaneous turns back, or no longer does.

const TYPE := &"vote_cast"

var player: int
var wants: bool


func _init(p_player: int, p_wants: bool) -> void:
	player = p_player
	wants = p_wants


static func from_dict(d: Dictionary) -> VoteCastEvent:
	return new(int(d["player"]), bool(d["wants"]))


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"player": player, "wants": wants}
