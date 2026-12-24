class_name VoteOrder
extends AdventureOrder
## A vote for simultaneous turns, or taking it back (docs/strategic design/map-turns-and-orders.md §3). Allowed at any time
## while turns go one after another, also while somebody else plays.

const TYPE := &"vote_simultaneous"

var wants: bool


func _init(p_player: int, p_wants: bool) -> void:
	player = p_player
	wants = p_wants


static func from_dict(d: Dictionary) -> VoteOrder:
	return new(int(d["player"]), bool(d["wants"]))


func order_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"player": player, "wants": wants}
