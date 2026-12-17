class_name MoveAnimation
extends EventAnimation
## UnitMovedEvent: the figure runs along the path step by step, turning toward each step.

const STEP_SECONDS := 0.12
const DIAGONAL_FACTOR := 1.4


func event_type() -> StringName:
	return UnitMovedEvent.TYPE


func play(event: BattleEvent) -> void:
	var moved := event as UnitMovedEvent
	var view := stage.view(moved.unit_id)
	if view == null:
		return
	view.figure().set_moving(true)
	var tween := stage.create_tween()
	var previous := moved.from
	for anchor in moved.path:
		var target := stage.position_for(moved.unit_id, anchor)
		var seconds := STEP_SECONDS * (DIAGONAL_FACTOR if GridMath.is_diagonal(anchor - previous) else 1.0)
		tween.tween_callback(view.face.bind(target))
		tween.tween_property(view, "position", target, seconds)
		previous = anchor
	await tween.finished
	view.figure().set_moving(false)
