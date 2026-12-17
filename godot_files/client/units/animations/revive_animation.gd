class_name ReviveAnimation
extends EventAnimation
## UnitRevivedEvent: a destroyed stack's view is built again at the event's anchor with the event's count
## (the battle state is read only for static data, from the unit or its corpse) and grows back up.

const GROW_SECONDS := 0.35


func event_type() -> StringName:
	return UnitRevivedEvent.TYPE


func play(event: BattleEvent) -> void:
	var revived := event as UnitRevivedEvent
	if stage.has_unit(revived.unit_id):
		return
	var unit := stage.unit_or_corpse(revived.unit_id)
	if unit == null:
		return
	var view := stage.add_unit(unit, revived.anchor, revived.count)
	view.scale = DeathAnimation.SQUASHED
	var tween := stage.create_tween()
	tween.tween_property(view, "scale", Vector3.ONE, GROW_SECONDS)
	await tween.finished
	view.figure().play(UnitAction.REVIVE)
