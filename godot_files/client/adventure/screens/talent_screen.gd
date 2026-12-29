class_name TalentScreen
extends ChoiceScreen
## The talents of a hero: those a level-up offers (TalentOffers), and below what it knows.

const ICONS: TalentIcons = preload("res://client/adventure/heroes/talent_icons.tres")
const DEEPER := "Build on what you know"
const NEW := "Learn something new"


func _choices() -> Array:
	var out := []
	var rules := context.state.rules
	for talent in TalentOffers.of(context.state, context.hero()):
		var choice := Choice.new()
		choice.heading = NEW if talent.requires.is_empty() else DEEPER
		choice.title = talent.display_name
		choice.text = talent.description
		choice.icon = ICONS.icon_for(talent, rules)
		choice.letters = talent.display_name.left(1)
		choice.color = ICONS.color_for(talent, rules)
		choice.order = LearnTalentOrder.new(context.player, context.hero_id, talent.id)
		out.append(choice)
	return out


func _button_text() -> String:
	return "Learn"
