class_name RedeployAnimation
extends EventAnimation
## UnitRedeployedEvent (turn 0, docs/design/deployment.md): the view hops to its new anchor. No clip: it is a
## placement, not a walk.

const SECONDS := 0.2
const HOP_HEIGHT := 0.5


func event_type() -> StringName:
	return UnitRedeployedEvent.TYPE


func play(event: BattleEvent) -> void:
	var redeployed := event as UnitRedeployedEvent
	var view := stage.view(redeployed.unit_id)
	if view == null:
		return
	var start := view.position
	var end := stage.position_for(redeployed.unit_id, redeployed.to)
	var tween := stage.create_tween()
	tween.tween_method(func(t: float) -> void:
		view.position = start.lerp(end, t) + Vector3(0.0, sin(t * PI) * HOP_HEIGHT, 0.0), 0.0, 1.0, SECONDS)
	await tween.finished
	view.position = end
