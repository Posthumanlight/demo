class_name HeroMovedEvent
extends AdventureEvent
## A hero walked from `from` through every tile in `path`; the last one is where it stands now.

const TYPE := &"hero_moved"

var hero_id: int
var from: Vector2i
var path: Array[Vector2i] = []


func _init(p_hero_id: int, p_from: Vector2i, p_path: Array[Vector2i]) -> void:
	hero_id = p_hero_id
	from = p_from
	path = p_path.duplicate()


static func from_dict(d: Dictionary) -> HeroMovedEvent:
	return new(int(d["hero"]), SimCodec.decode_cell(d["from"]), SimCodec.decode_path(d["path"]))


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"hero": hero_id, "from": SimCodec.encode_cell(from), "path": SimCodec.encode_path(path)}
