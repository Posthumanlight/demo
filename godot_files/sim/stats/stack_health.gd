class_name StackHealth
extends RefCounted
## HP of a stack of identical creatures (docs/design/units-and-stats.md §1):
## `count` creatures, all at full HP except the top one with `top_hp`.
## Pure math: callers pass the current max HP per creature (`hp` stat).

var count: int
var top_hp: int
var starting_count: int


func _init(p_count: int, hp: int) -> void:
	count = maxi(p_count, 0)
	starting_count = count
	top_hp = hp if count > 0 else 0


## An independent copy (for previews: apply damage to the copy, never to the live stack).
## Static on purpose: naming the script's own class_name inside an instance method creates a script
## self-reference that Godot reports as leaked at exit.
static func copy_of(source: StackHealth) -> StackHealth:
	var c := StackHealth.new(source.starting_count, 1)
	c.count = source.count
	c.top_hp = source.top_hp
	return c


func is_dead() -> bool:
	return count == 0


func total(hp: int) -> int:
	return 0 if count == 0 else (count - 1) * hp + top_hp


## Removes HP; returns the number of creatures killed.
func take_damage(amount: int, hp: int) -> int:
	if amount <= 0 or is_dead():
		return 0
	var before := count
	_set_total(maxi(0, total(hp) - amount), hp)
	return before - count


## Restores the top creature only (never revives); returns HP actually healed.
func heal(amount: int, hp: int) -> int:
	if amount <= 0 or is_dead():
		return 0
	var new_top := mini(hp, top_hp + amount)
	var healed := new_top - top_hp
	top_hp = new_top
	return healed


## Adds HP that can revive creatures, up to starting_count (also from a dead stack); returns creatures revived.
func resurrect(amount: int, hp: int) -> int:
	if amount <= 0:
		return 0
	var before := count
	_set_total(mini(starting_count * hp, total(hp) + amount), hp)
	return count - before


## Max HP per creature changed: every creature gains/loses the difference; never kills.
func on_max_hp_changed(old_hp: int, new_hp: int) -> void:
	if is_dead():
		return
	top_hp = clampi(top_hp + new_hp - old_hp, 1, new_hp)


func _set_total(value: int, hp: int) -> void:
	if value <= 0:
		count = 0
		top_hp = 0
		return
	count = (value + hp - 1) / hp
	top_hp = value - (count - 1) * hp
