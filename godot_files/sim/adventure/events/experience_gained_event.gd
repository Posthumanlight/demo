class_name ExperienceGainedEvent
extends AdventureEvent
## A hero gained experience, its bonus included.

const TYPE := &"experience_gained"

var player: int
var hero_id: int
var amount: int
## The object or guard it comes from.
var source_id: int


func _init(p_player: int, p_hero_id: int, p_amount: int, p_source_id: int) -> void:
	player = p_player
	hero_id = p_hero_id
	amount = p_amount
	source_id = p_source_id


static func from_dict(d: Dictionary) -> ExperienceGainedEvent:
	return new(int(d["player"]), int(d["hero"]), int(d["amount"]), int(d["source"]))


func event_type() -> StringName:
	return TYPE


func audience() -> int:
	return player


func _payload() -> Dictionary:
	return {"player": player, "hero": hero_id, "amount": amount, "source": source_id}
