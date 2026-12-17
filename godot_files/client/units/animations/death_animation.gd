class_name DeathAnimation
extends EventAnimation
## UnitDiedEvent: the stack leaves the board at once. A figure with a death clip plays it (playback waits for
## the clip's `wait` share) and the body lingers briefly; a figure without one is squashed flat.

const SQUASH_SECONDS := 0.35
const SQUASHED := Vector3(1.0, 0.05, 1.0)
## How long the body stays on its last pose after the death clip, without holding up playback.
const BODY_LINGER_SECONDS := 0.4


func event_type() -> StringName:
	return UnitDiedEvent.TYPE


func play(event: BattleEvent) -> void:
	var view := stage.take_view((event as UnitDiedEvent).unit_id)
	if view == null:
		return
	var timing := view.figure().play(UnitAction.DEATH)
	if timing.is_none():
		var tween := stage.create_tween()
		tween.tween_property(view, "scale", SQUASHED, SQUASH_SECONDS)
		await tween.finished
		view.queue_free()
		return
	await stage.wait(timing.wait)
	var remaining := timing.duration - timing.wait + BODY_LINGER_SECONDS
	stage.get_tree().create_timer(remaining).timeout.connect(view.queue_free)
