class_name TurnEntry
extends RefCounted
## One actor's place in a round (docs/design/turn-order-and-actions.md §1.1): a unit, or a side's commander
## (is_commander = true), which goes before its side's units of equal speed.

var actor_id: int
var side: int
## Effective speed when the round starts.
var speed: int
var is_commander: bool


func _init(p_actor_id: int, p_side: int, p_speed: int, p_is_commander: bool = false) -> void:
	actor_id = p_actor_id
	side = p_side
	speed = p_speed
	is_commander = p_is_commander
