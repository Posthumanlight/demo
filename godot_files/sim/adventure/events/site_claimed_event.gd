class_name SiteClaimedEvent
extends AdventureEvent
## A site or building with lasting effects has a new owner. `previous`: who had it before, 0 = nobody.

const TYPE := &"site_claimed"

var hero_id: int
var object_id: int
var player: int
var previous: int


func _init(p_hero_id: int, p_object_id: int, p_player: int, p_previous: int) -> void:
	hero_id = p_hero_id
	object_id = p_object_id
	player = p_player
	previous = p_previous


static func from_dict(d: Dictionary) -> SiteClaimedEvent:
	return new(int(d["hero"]), int(d["object"]), int(d["player"]), int(d["previous"]))


func event_type() -> StringName:
	return TYPE


func used_id() -> int:
	return object_id


func _payload() -> Dictionary:
	return {"hero": hero_id, "object": object_id, "player": player, "previous": previous}
