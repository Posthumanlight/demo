class_name PlayerTurn
extends RefCounted
## One player's day while it is being played: an own copy of the map's state on which orders act at once, and the log to
## repeat them on the true one.

var player := 0
## The player's own copy; the truth doesn't change before the turn is brought together with the others'.
var state: AdventureState
## Accepted orders that changed the map.
var orders: Array[AdventureOrder] = []
var events: Array[AdventureEvent] = []
var ended := false


static func create(p_player: int, p_state: AdventureState) -> PlayerTurn:
	var out := new()
	out.player = p_player
	out.state = p_state
	return out
