class_name ScreenOpenedEvent
extends AdventureEvent
## A hero ended its walk at a thing with a window (city, market, ...). The client maps `screen` to the window.

const TYPE := &"screen_opened"

var player: int
var hero_id: int
var object_id: int
var screen: StringName


func _init(p_player: int, p_hero_id: int, p_object_id: int, p_screen: StringName) -> void:
	player = p_player
	hero_id = p_hero_id
	object_id = p_object_id
	screen = p_screen


static func from_dict(d: Dictionary) -> ScreenOpenedEvent:
	return new(int(d["player"]), int(d["hero"]), int(d["object"]), StringName(str(d["screen"])))


func event_type() -> StringName:
	return TYPE


func audience() -> int:
	return player


func _payload() -> Dictionary:
	return {"player": player, "hero": hero_id, "object": object_id, "screen": String(screen)}
