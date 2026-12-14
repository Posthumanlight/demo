class_name MapGenConstraints
extends Resource
## What a generated map must satisfy (procedural-battle-maps.md §6).

@export var min_routes := 1
@export var min_routes_large := 0
## 0 = no cap.
@export var max_routes := 0
## (0, 0) = no check.
@export var choke_width := Vector2i(0, 0)
@export var min_front_width := 1
@export var open_pct := Vector2i(0, 100)
@export var rough_pct := Vector2i(0, 100)
@export var blocking_pct := Vector2i(0, 100)
@export var contact_turns := Vector2i(0, 100)
## 0 = none.
@export var max_sightline := 0
@export var fairness_tolerance := 2
@export var route_separation := 3
@export var route_slack_pct := 50


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if min_routes < 0 or min_routes_large < 0 or max_routes < 0:
		errors.append("constraints route counts must be >= 0")
	if max_routes > 0 and min_routes > max_routes:
		errors.append("constraints.min_routes %d exceeds max_routes %d" % [min_routes, max_routes])
	if min_front_width < 0 or max_sightline < 0:
		errors.append("constraints.min_front_width and max_sightline must be >= 0")
	if fairness_tolerance < 0 or route_separation < 0 or route_slack_pct < 0:
		errors.append("constraints fairness_tolerance, route_separation and route_slack_pct must be >= 0")
	_check_range(errors, "choke_width", choke_width, 0)
	_check_range(errors, "open_pct", open_pct, 100)
	_check_range(errors, "rough_pct", rough_pct, 100)
	_check_range(errors, "blocking_pct", blocking_pct, 100)
	_check_range(errors, "contact_turns", contact_turns, 0)
	return errors


static func _check_range(errors: PackedStringArray, label: String, v: Vector2i, max_value: int) -> void:
	if v.x < 0 or v.x > v.y or (max_value > 0 and v.y > max_value):
		errors.append("constraints.%s %s must be an ordered, non-negative range%s" % [label, v,
				(" within 0..%d" % max_value) if max_value > 0 else ""])
