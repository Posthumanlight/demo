class_name HealthAnimation
extends EventAnimation
## UnitHealthChangedEvent: the label shows the new count.


func event_type() -> StringName:
	return UnitHealthChangedEvent.TYPE


func play(event: BattleEvent) -> void:
	var changed := event as UnitHealthChangedEvent
	var view := stage.view(changed.unit_id)
	if view != null:
		view.set_label(stage.label_text(changed.unit_id, changed.count))
