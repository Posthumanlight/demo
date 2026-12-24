class_name AdventureOrder
extends SimOrder
## Base of everything a player or AI can ask for on the adventure map. Plain data; AdventureEngine is the only way in.

## Bump when the serialized shape of any order changes.
const VERSION := 1

## Who gives it.
var player := 0


func version() -> int:
	return VERSION
