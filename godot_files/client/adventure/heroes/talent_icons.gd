class_name TalentIcons
extends Resource
## The pictures and colours of talents (client only): client/adventure/heroes/talent_icons.tres. A talent without one of its own has
## that of the talent it needs first, so a skill needs a single picture for its ranks and perks.

const PATH := "res://client/adventure/heroes/talent_icons.tres"
const FALLBACK_COLOR := Color(0.4, 0.42, 0.48)

## Talent id -> square picture with transparency.
@export var icons: Dictionary[StringName, Texture2D] = {}
## Talent id -> what is behind its letter as long as there is no picture.
@export var colors: Dictionary[StringName, Color] = {}
## The same for experience, as something a chest offers.
@export var experience_icon: Texture2D
@export var experience_color := Color(0.45, 0.35, 0.7)


## Null without a picture.
func icon_for(talent: TalentDef, rules: AdventureRules) -> Texture2D:
	return _find(icons, talent, rules, null)


func color_for(talent: TalentDef, rules: AdventureRules) -> Color:
	return _find(colors, talent, rules, FALLBACK_COLOR)


static func _find(looks: Dictionary, talent: TalentDef, rules: AdventureRules, fallback: Variant) -> Variant:
	var current := talent
	while current != null:
		if looks.has(current.id):
			return looks[current.id]
		current = rules.talent(current.requires[0]) if not current.requires.is_empty() else null
	return fallback
