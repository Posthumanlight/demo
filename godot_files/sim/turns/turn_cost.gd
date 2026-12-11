class_name TurnCost
extends RefCounted
## What an order uses up of the active unit's turn (docs/design/turn-order-and-actions.md §3.1).
## Order handlers declare it (BattleOrderHandler.turn_cost); TurnState checks and pays it.

## Uses the turn's one move.
var uses_move := false
## Uses the turn's one action (`consumes_action`).
var uses_action := false
## The turn ends after the order resolves (`ends_turn`).
var ends_turn := false


func _init(p_uses_move: bool = false, p_uses_action: bool = false, p_ends_turn: bool = false) -> void:
	uses_move = p_uses_move
	uses_action = p_uses_action
	ends_turn = p_ends_turn
