class_name AttackAnimation
extends EventAnimation
## AttackEvent: the attacker turns to the target and plays its attack. At the clip's impact a melee attacker
## lunges at the target, a ranged one fires a projectile in its visual's colour. Playback moves on (to the
## damage) as soon as the hit lands; the attacker's clip finishes on its own, as a cast does.

const LUNGE_SECONDS := 0.14
const LUNGE_SHARE := 0.35
const SHOT_SECONDS := 0.18


func event_type() -> StringName:
	return AttackEvent.TYPE


func play(event: BattleEvent) -> void:
	var attack := event as AttackEvent
	var attacker := stage.view(attack.attacker_id)
	var target := stage.view(attack.target_id)
	if attacker == null or target == null:
		return
	attacker.face(target.position)
	var action := UnitAction.ATTACK_MELEE if attack.is_melee else UnitAction.ATTACK_RANGED
	var timing := attacker.figure().play(action)
	if timing.impact > 0.0:
		await stage.wait(timing.impact)
	if attack.is_melee:
		await _lunge(attacker, target)
	else:
		await _shoot(attack.attacker_id, attacker, target)


func _lunge(attacker: UnitView, target: UnitView) -> void:
	var home := attacker.position
	var tween := stage.create_tween()
	tween.tween_property(attacker, "position", home.lerp(target.position, LUNGE_SHARE), LUNGE_SECONDS)
	tween.tween_property(attacker, "position", home, LUNGE_SECONDS)
	await tween.finished


func _shoot(attacker_id: int, attacker: UnitView, target: UnitView) -> void:
	var shot := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.08
	mesh.height = 0.16
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = stage.projectile_color(attacker_id)
	mesh.material = material
	shot.mesh = mesh
	stage.spawn(shot)
	shot.position = chest(attacker)
	var tween := stage.create_tween()
	tween.tween_property(shot, "position", chest(target), SHOT_SECONDS)
	await tween.finished
	shot.queue_free()
