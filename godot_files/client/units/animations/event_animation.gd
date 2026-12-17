class_name EventAnimation
extends RefCounted
## Plays one battle event type on the units stage. One class per event type; UnitEventAnimations registers
## them on a BattleEventPlayer. Figures report timing; generic effects (paths, lunges, projectiles, popups)
## live here, so every figure kind animates the same way.

var stage: UnitsView


func _init(p_stage: UnitsView) -> void:
	stage = p_stage


func event_type() -> StringName:
	push_error("EventAnimation.event_type not overridden")
	return &""


## May be a coroutine; event playback awaits it.
func play(_event: BattleEvent) -> void:
	push_error("EventAnimation.play not overridden")


## Mid-height of a view (where projectiles leave and arrive).
static func chest(view: UnitView) -> Vector3:
	return view.position + Vector3(0.0, view.figure().top_height() * 0.6, 0.0)
