class_name HeroesMetEvent
extends AdventureEvent
## A hero entered the territory of another player's hero.

const TYPE := &"heroes_met"

var hero_id: int
var other_id: int
var territory: int


func _init(p_hero_id: int, p_other_id: int, p_territory: int) -> void:
	hero_id = p_hero_id
	other_id = p_other_id
	territory = p_territory


static func from_dict(d: Dictionary) -> HeroesMetEvent:
	return new(int(d["hero"]), int(d["other"]), int(d["territory"]))


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"hero": hero_id, "other": other_id, "territory": territory}
