class_name MoveHeroOrder
extends AdventureOrder
## Walk a hero along a full path of tiles, without the one it stands on
## (docs/strategic design/map-turns-and-orders.md §4.1).

const TYPE := &"move_hero"

var hero_id: int
var path: Array[Vector2i] = []


func _init(p_player: int, p_hero_id: int, p_path: Array[Vector2i]) -> void:
	player = p_player
	hero_id = p_hero_id
	path = p_path.duplicate()


static func from_dict(d: Dictionary) -> MoveHeroOrder:
	return new(int(d["player"]), int(d["hero"]), SimCodec.decode_path(d["path"]))


func order_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"player": player, "hero": hero_id, "path": SimCodec.encode_path(path)}
