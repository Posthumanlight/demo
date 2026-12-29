class_name ChooseOrder
extends SiteOrder
## Take one of the things the object a hero stands at offers, e.g. a chest's gold (docs/strategic design/items-and-map-sites.md §4).

const TYPE := &"choose"

## Index into ChoiceEffect.options.
var option: int


func _init(p_player: int, p_hero_id: int, p_object_id: int, p_option: int) -> void:
	super(p_player, p_hero_id, p_object_id)
	option = p_option


static func from_dict(d: Dictionary) -> ChooseOrder:
	return new(int(d["player"]), int(d["hero"]), int(d["object"]), int(d["option"]))


func order_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return super().merged({"option": option})
