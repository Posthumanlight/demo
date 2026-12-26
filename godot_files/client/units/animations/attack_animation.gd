class_name AttackAnimation
extends EventAnimation
## AttackEvent: the attacker turns to the target and plays its attack. At the clip's impact a ranged attacker plays
## its shot VFX (BattleVfx: its own, else the default shot) and playback moves on to the damage when it lands. In
## melee the target turns to its attacker, which steps in so that each strike of its clip touches the target
## (MeleeLunge; with several attack clips, the one whose footwork fits that step best), with the impact VFX (if any)
## at the contact point; playback moves on to the damage at the last strike while the attacker steps back on its own.
## The attacker's clip finishes on its own, as a cast does.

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
	var option := 0
	if attack.is_melee:
		var apart := Vector2(target.position.x - attacker.position.x, target.position.z - attacker.position.z).length()
		option = MeleeLunge.choose(attacker.figure().melee_options(action), apart, target.figure().hit_volume())
	var timing := attacker.figure().play(action, option)
	var effect := vfx.attack_vfx(stage.visual_for(attack.attacker_id), action)
	var tint := stage.vfx_tint(attack.attacker_id)
	if attack.is_melee:
		await _melee(attacker, target, timing, effect, tint)
		return
	if timing.impact > 0.0:
		await stage.wait(timing.impact)
	if effect != null:
		await vfx.player.play_shot(effect, chest(attacker), chest(target), tint)


## The lunge, on one clock: the frame time, in step with the attacker's clip. At every strike the melee effect plays
## where the weapon meets the target's body; all but the last also knock the target back. Returns at the last strike,
## so the damage (its hit clip, knock and number) plays in that same frame; the attacker steps back on its own.
func _melee(attacker: UnitView, target: UnitView, timing: FigureTiming, effect: VfxDef, tint: Color) -> void:
	target.turn_to(attacker.position)
	var home := attacker.position
	var toward := target.position - home
	toward.y = 0.0
	var lunge := MeleeLunge.plan(timing, toward.length(), attacker.figure().hit_volume(), attacker.figure().top_height(),
		target.figure().hit_volume())
	toward = toward.normalized()
	var run := attacker.begin_lunge()
	var clock := 0.0
	for i in lunge.strike_count():
		clock = await _lunge_until(lunge.strike_times[i], clock, attacker, lunge, toward, run)
		if not is_instance_valid(stage) or not is_instance_valid(attacker) or not is_instance_valid(target):
			return
		if effect != null:
			var contact := home + _facing(toward) * lunge.contact_point(i, target.figure().hit_volume())
			vfx.player.play_once(effect.impact, contact, contact + toward, tint)  # its hold doesn't delay the reaction
		if i < lunge.strike_count() - 1:
			target.knock(toward)
	_lunge_until(lunge.duration, clock, attacker, lunge, toward, run)


## Moves the attacker along its lunge until `until` (seconds from the attack's start); returns the time reached. Stops
## at once when the attacker or the stage is removed meanwhile.
func _lunge_until(until: float, clock: float, attacker: UnitView, lunge: MeleeLunge, toward: Vector3, run: int) -> float:
	while clock < until:
		await stage.next_frame()
		if not is_instance_valid(stage) or not stage.is_inside_tree() or not is_instance_valid(attacker):
			return until
		clock += stage.get_process_delta_time()
		attacker.set_lunge(toward * lunge.offset_at(clock), run)
	return clock


## The attacker's space (+Z = `toward`) in the stage's.
static func _facing(toward: Vector3) -> Basis:
	return Basis(Vector3.UP, atan2(toward.x, toward.z))
