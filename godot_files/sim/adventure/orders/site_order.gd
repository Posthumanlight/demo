class_name SiteOrder
extends AdventureOrder
## Base of the orders a hero can be given where it stands: to use what the thing at its tile offers
## (docs/strategic design/items-and-map-sites.md §4). SiteOrderHandler has the rules they share.

var hero_id: int
var object_id: int


func _init(p_player: int, p_hero_id: int, p_object_id: int) -> void:
	player = p_player
	hero_id = p_hero_id
	object_id = p_object_id


func _payload() -> Dictionary:
	return {"player": player, "hero": hero_id, "object": object_id}
