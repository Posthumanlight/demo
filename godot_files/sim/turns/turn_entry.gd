class_name TurnEntry
extends RefCounted
## One actor's place in a round (docs/design/turn-order-and-actions.md §1.1). Units supply entries now;
## heroes will add theirs (is_hero = true) without changing the sort.

var actor_id: int
var side: int
## Effective speed when the round starts.
var speed: int
var is_hero: bool


func _init(p_actor_id: int, p_side: int, p_speed: int, p_is_hero: bool = false) -> void:
	actor_id = p_actor_id
	side = p_side
	speed = p_speed
	is_hero = p_is_hero
