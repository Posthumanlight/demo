class_name ResourcesPaidEvent
extends AdventureEvent
## A player spent something from its stock.

const TYPE := &"resources_paid"

var player: int
## Resource id -> amount, all positive.
var amounts: Dictionary[StringName, int] = {}


func _init(p_player: int, p_amounts: Dictionary[StringName, int]) -> void:
	player = p_player
	amounts = p_amounts.duplicate()


static func from_dict(d: Dictionary) -> ResourcesPaidEvent:
	return new(int(d["player"]), ResourceAmounts.decode(d["amounts"]))


func event_type() -> StringName:
	return TYPE


func audience() -> int:
	return player


func _payload() -> Dictionary:
	return {"player": player, "amounts": ResourceAmounts.encode(amounts)}
