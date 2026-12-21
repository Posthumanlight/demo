class_name AttackAnimation
extends EventAnimation
## AttackEvent: the attacker turns to the target and plays its attack. At the clip's impact a ranged attacker
## plays its shot VFX (BattleVfx: its own, else the default shot) and playback moves on to the damage when it
## lands. A melee attacker steps toward the target and back (MeleeLunge: synced to the clip's lunge window and
## sized by its weapon's reach when the figure reports them, else a bump at the impact) and plays its impact VFX
## (if any) at the strike; playback moves on to the damage there while the attacker steps back on its own. The
## attacker's clip finishes on its own, as a cast does.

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
	var effect := vfx.attack_vfx(stage.visual_for(attack.attacker_id), action)
	var tint := stage.vfx_tint(attack.attacker_id)
	if attack.is_melee:
		await _melee(attacker, target, timing, effect, tint)
		return
	if timing.impact > 0.0:
		await stage.wait(timing.impact)
	if effect != null:
		await vfx.player.play_shot(effect, chest(attacker), chest(target), tint)


## Steps in and strikes on MeleeLunge's schedule (seconds from the attack's start), then returns: playback moves on
## to the damage at the strike, as a ranged attack's does when its shot lands. The attacker steps back on its own.
func _melee(attacker: UnitView, target: UnitView, timing: FigureTiming, effect: VfxDef, tint: Color) -> void:
	var home := attacker.position
	var lunge := MeleeLunge.plan(timing, home, target.position, target.figure().body_radius())
	var clock := 0.0
	clock = await _wait_until(clock, lunge.step_in_at)
	await _step(attacker, lunge.peak)
	clock += MeleeLunge.LUNGE_SECONDS
	clock = await _wait_until(clock, lunge.strike_at)
	if effect != null:
		await vfx.player.play_impact(effect, chest(target), chest(target) + (target.position - home), tint)
		clock += maxf(effect.impact_hold_seconds, 0.0)  # play_impact holds exactly this long
	_step_back_later(attacker, lunge.peak, home, maxf(lunge.step_out_at - clock, 0.0))


## Not awaited: runs while later events play. An attacker that was removed, or moved by a later animation, is
## left alone (that animation owns its position now).
func _step_back_later(attacker: UnitView, peak: Vector3, home: Vector3, delay: float) -> void:
	if delay > 0.0:
		await stage.wait(delay)
	if not is_instance_valid(attacker) or not attacker.position.is_equal_approx(peak):
		return
	await _step(attacker, home)


func _wait_until(clock: float, at: float) -> float:
	if at > clock:
		await stage.wait(at - clock)
		return at
	return clock


## Bound to the attacker's view, so the tween dies with it.
func _step(attacker: UnitView, to: Vector3) -> void:
	var tween := attacker.create_tween()
	tween.tween_property(attacker, "position", to, MeleeLunge.LUNGE_SECONDS)
	await tween.finished
