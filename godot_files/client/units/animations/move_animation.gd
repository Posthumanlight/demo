class_name MoveAnimation
extends EventAnimation
## UnitMovedEvent: the figure runs along the path step by step, turning toward each step.

const STEP_SECONDS := 0.12


func event_type() -> StringName:
	return UnitMovedEvent.TYPE


func play(event: BattleEvent) -> void:
	var moved := event as UnitMovedEvent
	var view := stage.view(moved.unit_id)
	if view == null:
		return
	var place := func(anchor: Vector2i) -> Vector3: return stage.position_for(moved.unit_id, anchor)
	await PathWalk.new().run(view, moved.from, moved.path, place, STEP_SECONDS)
