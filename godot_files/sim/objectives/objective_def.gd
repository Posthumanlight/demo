class_name ObjectiveDef
extends Resource
## Base of all objective definitions (docs/design/objectives-and-victory.md §3). Data and evaluator
## at once, stateless, like Condition. Subclasses override the evaluator methods they need; the
## defaults are neutral (reacts to nothing, scores nothing, not dealable).
## Context and mission params are RefCounted to keep the script graph acyclic; leaves cast them.

enum Category { PRIMARY, SECONDARY }

@export var id: StringName
@export var display_name: String = ""
@export var category: Category = Category.PRIMARY
## Victory points scored (per scoring event, see the subclass).
@export var vp: int = 1


func validate(_tags: TagRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	if id == &"":
		errors.append("objective has an empty id")
	if vp < 1:
		errors.append("objective '%s' has vp %d, must be at least 1" % [id, vp])
	return errors


## Event types this objective wants to see in on_event.
func reacts_to() -> Array[StringName]:
	return []


## VP scored for this event (0 = none).
func on_event(_ctx: RefCounted, _mission: RefCounted, _event: BattleEvent) -> int:
	return 0


## VP scored when a round ends.
func on_round_end(_ctx: RefCounted, _mission: RefCounted) -> int:
	return 0


## Param sets this secondary can be dealt with for a side (empty = not dealable).
func candidates(_ctx: RefCounted, _side: int) -> Array[Dictionary]:
	return []


## False once the mission can no longer be completed (it is then discarded).
func is_possible(_ctx: RefCounted, _mission: RefCounted) -> bool:
	return true


## Display text: display_name with {key} placeholders filled from the params.
func describe(params: Dictionary) -> String:
	return display_name.format(params)
