class_name HeroDef
extends Resource
## A hero as authored in data (docs/strategic design/heroes.md §2): data/adventure/heroes/<id>.tres. It holds the map side
## only; what the hero is in battle is its commander file. Model and portrait are client data keyed by `id`.

@export var id: StringName
@export var display_name: String
## Faction id, as in the unit folders.
@export var faction: StringName
## What it is in battle.
@export var commander: CommanderDef
## Movement points per day.
@export var movement := 60


func validate() -> PackedStringArray:
	if id == &"":
		return PackedStringArray(["a hero has an empty id"])
	var errors := PackedStringArray()
	if commander == null:
		errors.append("hero '%s': no commander" % id)
	if movement < 1:
		errors.append("hero '%s': movement must be >= 1" % id)
	return errors
