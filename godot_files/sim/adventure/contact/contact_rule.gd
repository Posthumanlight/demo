class_name ContactRule
extends RefCounted
## One kind of army a walking hero can meet (docs/strategic design/map-turns-and-orders.md §4.3). Any contact stops the hero
## and costs it the rest of the day's movement; the rule says who is met and what comes of it. The route planner asks the same
## `met`, so a route never promises more than the hero can walk.


## Ids of everybody the hero meets by stepping from one tile to the next, sorted; empty = no contact. Pure.
func met(_state: AdventureState, _hero: AdventureHero, _from: Vector2i, _to: Vector2i) -> PackedInt32Array:
	push_error("%s must override met()" % get_script().resource_path)
	assert(false)
	return PackedInt32Array()


## What comes of meeting them. The hero already stands on its last tile.
func resolve(_state: AdventureState, _hero: AdventureHero, _ids: PackedInt32Array) -> Array[AdventureEvent]:
	push_error("%s must override resolve()" % get_script().resource_path)
	assert(false)
	return []


## Whether those it met no longer stand in the way the next day (a beaten guard).
func clears_the_way() -> bool:
	return false


## Whether the hero may still visit the tile it was stopped on.
func allows_visit() -> bool:
	return true
