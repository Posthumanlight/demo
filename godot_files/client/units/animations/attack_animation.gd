class_name AttackAnimation
extends EventAnimation
## AttackEvent: the attacker turns to the target and plays its attack. At the clip's impact a ranged attacker
## plays its shot VFX (BattleVfx: its own, else the default shot) and playback moves on to the damage when it
## lands; a melee attacker lunges at the target, plays its impact VFX (if any) at the peak and steps back. The
## attacker's clip finishes on its own, as a cast does.

const LUNGE_SECONDS := 0.14
const LUNGE_SHARE := 0.35

var vfx: BattleVfx


func _init(p_stage: UnitsView, p_vfx: BattleVfx) -> void:
	super(p_stage)
	vfx = p_vfx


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
	var effect := vfx.attack_vfx(stage.visual_for(attack.attacker_id), action)
	var tint := stage.vfx_tint(attack.attacker_id)
	if attack.is_melee:
		await _lunge(attacker, target, effect, tint)
	elif effect != null:
		await vfx.player.play_shot(effect, chest(attacker), chest(target), tint)


func _lunge(attacker: UnitView, target: UnitView, effect: VfxDef, tint: Color) -> void:
	var home := attacker.position
	var out := stage.create_tween()
	out.tween_property(attacker, "position", home.lerp(target.position, LUNGE_SHARE), LUNGE_SECONDS)
	await out.finished
	if effect != null:
		await vfx.player.play_impact(effect, chest(target), chest(target) + (target.position - home), tint)
	var back := stage.create_tween()
	back.tween_property(attacker, "position", home, LUNGE_SECONDS)
	await back.finished
