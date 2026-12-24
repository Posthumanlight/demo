class_name AdventureEvent
extends SimEvent
## Something that happened on the adventure map. Produced by order handlers, contacts, visits, the turn flow and the day end.

## Bump when the serialized shape of any event changes.
const VERSION := 1


func version() -> int:
	return VERSION


## The object or guard that only one player can have used on a day (ids are unique across both); 0 = none. Two players who
## used the same one clash (docs/strategic design/map-turns-and-orders.md §2.3).
func used_id() -> int:
	return 0
