class_name TalentDef
extends Resource
## Something a hero learns when it goes up a level (docs/strategic design/hero-talents.md §1): data/adventure/talents/<id>.tres.
## Ranks of a skill and perks are the same thing: talents that need others. Icons are client data keyed by `id`.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## Talents the hero must know first.
@export var requires: Array[StringName] = []
## How often it is offered, compared with the others.
@export var weight := 10
## What it changes in the hero's map stats (HeroStatIds).
@export var modifiers: Array[StatModifierDef] = []


## The modifier source id of this talent on a hero.
func source_id() -> StringName:
	return StringName("talent:%s" % id)


## `stats`: the registry of the heroes' map stats.
func validate(stats: StatRegistry, talent_ids: Array[StringName]) -> PackedStringArray:
	if id == &"":
		return PackedStringArray(["a talent has an empty id"])
	var problems := PackedStringArray()
	for needed in requires:
		if not talent_ids.has(needed):
			problems.append("unknown requirement '%s'" % needed)
	if weight < 1:
		problems.append("the weight must be >= 1")
	for modifier in modifiers:
		problems.append_array(modifier.validate(stats))
		if modifier.condition != null:
			problems.append("conditions only work in battle")
	var errors := PackedStringArray()
	for problem in problems:
		errors.append("talent '%s': %s" % [id, problem])
	return errors
