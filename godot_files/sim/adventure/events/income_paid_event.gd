class_name IncomePaidEvent
extends AdventureEvent
## A player's income at the end of a day.

const TYPE := &"income_paid"

var player: int
## Resource id -> amount.
var amounts: Dictionary[StringName, int] = {}


func _init(p_player: int, p_amounts: Dictionary[StringName, int]) -> void:
	player = p_player
	amounts = p_amounts.duplicate()


static func from_dict(d: Dictionary) -> IncomePaidEvent:
	var read: Dictionary[StringName, int] = {}
	for resource: String in d["amounts"]:
		read[StringName(resource)] = int(d["amounts"][resource])
	return new(int(d["player"]), read)


func event_type() -> StringName:
	return TYPE


func audience() -> int:
	return player


func _payload() -> Dictionary:
	var out := {}
	for resource in amounts:
		out[String(resource)] = amounts[resource]
	return {"player": player, "amounts": out}
