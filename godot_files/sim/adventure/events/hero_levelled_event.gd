class_name HeroLevelledEvent
extends AdventureEvent
## A hero went up to a level, maybe over several at once; each gives a talent to choose.

const TYPE := &"hero_levelled"

var player: int
var hero_id: int
var level: int


func _init(p_player: int, p_hero_id: int, p_level: int) -> void:
	player = p_player
	hero_id = p_hero_id
	level = p_level


static func from_dict(d: Dictionary) -> HeroLevelledEvent:
	return new(int(d["player"]), int(d["hero"]), int(d["level"]))


func event_type() -> StringName:
	return TYPE


func audience() -> int:
	return player


func _payload() -> Dictionary:
	return {"player": player, "hero": hero_id, "level": level}
