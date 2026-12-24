class_name MatchStartDef
extends Resource
## What every player starts a match with (docs/strategic design/heroes.md §4), until players can choose:
## data/adventure/match_start.tres.

## Resource id -> amount in stock.
@export var resources: Dictionary[StringName, int] = {}
## The heroes in player order.
@export var heroes: Array[StringName] = []


## The hero of a player (1, 2, …); repeats when there are more players than heroes.
func hero_for(player: int) -> StringName:
	return heroes[(player - 1) % heroes.size()]


func validate(hero_ids: Array[StringName], resource_ids: Array[StringName]) -> PackedStringArray:
	var errors := PackedStringArray()
	if heroes.is_empty():
		errors.append("match start: no heroes")
	for hero in heroes:
		if not hero_ids.has(hero):
			errors.append("match start: unknown hero '%s'" % hero)
	for resource in resources:
		if not resource_ids.has(resource):
			errors.append("match start: unknown resource '%s'" % resource)
		elif resources[resource] < 0:
			errors.append("match start: the amount of %s must be >= 0" % resource)
	return errors
