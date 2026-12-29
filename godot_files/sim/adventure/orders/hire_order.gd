class_name HireOrder
extends SiteOrder
## Hire creatures of one unit type at the camp a hero stands at (docs/strategic design/armies.md §2).

const TYPE := &"hire"

var unit_id: StringName
var count: int


func _init(p_player: int, p_hero_id: int, p_object_id: int, p_unit_id: StringName, p_count: int) -> void:
	super(p_player, p_hero_id, p_object_id)
	unit_id = p_unit_id
	count = p_count


static func from_dict(d: Dictionary) -> HireOrder:
	return new(int(d["player"]), int(d["hero"]), int(d["object"]), StringName(str(d["unit"])), int(d["count"]))


func order_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return super().merged({"unit": String(unit_id), "count": count})
