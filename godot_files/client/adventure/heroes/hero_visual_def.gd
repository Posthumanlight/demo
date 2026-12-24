class_name HeroVisualDef
extends Resource
## How a hero looks (client only): client/adventure/heroes/visuals/<hero id>.tres. The figure is a unit's visual, so heroes
## animate like units and may even share a model with one.

@export var hero_id: StringName
@export var figure: UnitVisualDef
## Square picture for the HUD; null = the hero's initial.
@export var portrait: Texture2D
