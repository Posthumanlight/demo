class_name TalentLearnedEvent
extends AdventureEvent
## A hero learned a talent.

const TYPE := &"talent_learned"

var player: int
var hero_id: int
var talent_id: StringName


func _init(p_player: int, p_hero_id: int, p_talent_id: StringName) -> void:
	player = p_player
	hero_id = p_hero_id
	talent_id = p_talent_id


static func from_dict(d: Dictionary) -> TalentLearnedEvent:
	return new(int(d["player"]), int(d["hero"]), StringName(str(d["talent"])))


func event_type() -> StringName:
	return TYPE


func audience() -> int:
	return player


func _payload() -> Dictionary:
	return {"player": player, "hero": hero_id, "talent": String(talent_id)}
