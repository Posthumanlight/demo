class_name ResourceGainedEvent
extends AdventureEvent
## A player got something on the map, to be spent at once.

const TYPE := &"resource_gained"

var player: int
var resource: StringName
var amount: int
var object_id: int


func _init(p_player: int, p_resource: StringName, p_amount: int, p_object_id: int) -> void:
	player = p_player
	resource = p_resource
	amount = p_amount
	object_id = p_object_id


static func from_dict(d: Dictionary) -> ResourceGainedEvent:
	return new(int(d["player"]), StringName(str(d["resource"])), int(d["amount"]), int(d["object"]))


func event_type() -> StringName:
	return TYPE


func audience() -> int:
	return player


func _payload() -> Dictionary:
	return {"player": player, "resource": String(resource), "amount": amount, "object": object_id}
