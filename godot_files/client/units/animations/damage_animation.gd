class_name DamageAnimation
extends EventAnimation
## DamageDealtEvent: the target flinches, recoils from the unit that hurt it (if that is on the board) and a damage
## number floats up ("CRIT" on critical hits). Playback doesn't wait for the number to fade.

const POPUP_SECONDS := 0.8
const POPUP_WAIT_SHARE := 0.4
const POPUP_RISE := 0.8
## Gap between the name label's centre and the popup, so the number clears the two-line label.
const LABEL_CLEARANCE := 0.35


func event_type() -> StringName:
	return DamageDealtEvent.TYPE


func play(event: BattleEvent) -> void:
	var damage := event as DamageDealtEvent
	var target := stage.view(damage.target_id)
	if target == null:
		return
	target.figure().play(UnitAction.HIT)
	var source := stage.view(damage.source_id)
	if source != null and source != target:
		target.knock(target.position - source.position)
	var popup := Label3D.new()
	popup.text = ("CRIT -%d" if damage.critical else "-%d") % damage.amount
	popup.modulate = Color(1.0, 0.85, 0.2) if damage.critical else Color(1.0, 0.35, 0.3)
	RenderOrder.world_label(popup)
	popup.font_size = 56
	popup.outline_size = 12
	popup.pixel_size = 0.006
	stage.spawn(popup)
	popup.position = target.position + Vector3(0.0, target.label_height() + LABEL_CLEARANCE, 0.0)
	var tween := stage.create_tween()
	tween.tween_property(popup, "position", popup.position + Vector3(0.0, POPUP_RISE, 0.0), POPUP_SECONDS)
	tween.parallel().tween_property(popup, "modulate:a", 0.0, POPUP_SECONDS)
	tween.tween_callback(popup.queue_free)
	await stage.wait(POPUP_SECONDS * POPUP_WAIT_SHARE)
