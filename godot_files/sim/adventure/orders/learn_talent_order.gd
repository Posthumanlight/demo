class_name LearnTalentOrder
extends AdventureOrder
## Choose one of the talents a level-up offers (docs/strategic design/hero-talents.md §3).

const TYPE := &"learn_talent"

var hero_id: int
var talent_id: StringName


func _init(p_player: int, p_hero_id: int, p_talent_id: StringName) -> void:
	player = p_player
	hero_id = p_hero_id
	talent_id = p_talent_id


static func from_dict(d: Dictionary) -> LearnTalentOrder:
	return new(int(d["player"]), int(d["hero"]), StringName(str(d["talent"])))


func order_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"player": player, "hero": hero_id, "talent": String(talent_id)}
