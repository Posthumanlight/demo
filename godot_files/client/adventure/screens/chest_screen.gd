class_name ChestScreen
extends ChoiceScreen
## What a chest offers (ChoiceEffect): one of it, or later.

const ICONS: TalentIcons = preload("res://client/adventure/heroes/talent_icons.tres")


func _choices() -> Array:
	var out := []
	var chest := context.offer(ChoiceEffect) as ChoiceEffect
	if chest == null or context.state.is_taken(context.object_id):
		return out
	for i in chest.options.size():
		var reward := chest.options[i]
		var choice := Choice.new()
		choice.title = reward.what()
		choice.letters = String(reward.gives()).left(1).to_upper()
		var is_experience := reward.gives() == GrantExperienceEffect.EXPERIENCE
		var look := ResourceChip.look_of(reward.gives())
		choice.icon = ICONS.experience_icon if is_experience else look.icon
		choice.color = ICONS.experience_color if is_experience else look.color
		choice.order = ChooseOrder.new(context.player, context.hero_id, context.object_id, i)
		out.append(choice)
	return out
