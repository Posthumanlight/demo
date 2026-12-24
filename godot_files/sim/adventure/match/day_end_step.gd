class_name DayEndStep
extends RefCounted
## One thing that happens when a day ends, after every player's turn (docs/strategic design/map-turns-and-orders.md §1).
## Registered on AdventureEngine in the order they run.


func run(_state: AdventureState) -> Array[AdventureEvent]:
	push_error("%s must override run()" % get_script().resource_path)
	assert(false)
	return []
