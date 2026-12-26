class_name MeleeLunge
extends RefCounted
## A melee attacker's movement over its attack: where it stands at each moment, as an offset toward the target (board
## metres, negative = away). Pure math over a FigureTiming; AttackAnimation plays it.
##   - Every strike gets its own step (StrikeContact: the weapon touches the body, whatever the weapon's length and the
##     target's size), and the step ends exactly at the strike.
##   - The clip's window (lunge_in / lunge_out) says when the first step starts and when the attacker steps back; it is
##     home when the clip ends.
##   - Without strikes (a block, a clip without marks) the attacker bumps the target with its own front, leaving at the
##     clip's impact.

## The shortest step in or back.
const LUNGE_SECONDS := 0.14
## Board metres per second a step without a window may take: a longer one takes longer.
const LUNGE_SPEED := 6.0
## Where a figure without strike marks touches the target: this share of its height.
const BUMP_HEIGHT := 0.6

## When each strike lands, seconds from the attack's start.
var strike_times := PackedFloat32Array()
## When the attacker is home again.
var duration := 0.0
var _distance := 0.0
var _bases := PackedVector3Array()
var _tips := PackedVector3Array()
var _steps := PackedFloat32Array()
## The movement's key points: seconds and offsets.
var _times := PackedFloat32Array()
var _offsets := PackedFloat32Array()


## `distance`: between the two figures' centres. `own` / `own_top`: the attacker's body, for the bump.
static func plan(timing: FigureTiming, distance: float, own: HitVolume, own_top: float, target: HitVolume) -> MeleeLunge:
	var lunge: MeleeLunge = new()
	lunge._distance = distance
	for i in timing.strike_count():
		lunge._add_strike(timing.strike_times[i], timing.strike_bases[i], timing.strike_tips[i], target)
	if lunge.strike_count() == 0:
		lunge._plan_bump(timing, own, own_top, target)
	else:
		lunge._plan_strikes(timing)
	return lunge


## Which of a figure's melee clips (UnitFigure.melee_options) has footwork for the step nearest to the one its last strike
## needs. 0 when there is nothing to choose.
static func choose(options: Array[FigureTiming], distance: float, target: HitVolume) -> int:
	var best := 0
	var best_error := INF
	for i in options.size():
		var last := options[i].strike_count() - 1
		if last < 0:
			continue
		var needed := StrikeContact.step(options[i].strike_bases[last], options[i].strike_tips[last], target, distance)
		var error := absf(needed - options[i].step)
		if error < best_error:
			best_error = error
			best = i
	return best


func strike_count() -> int:
	return _steps.size()


## Board metres toward the target, `seconds` after the attack's start.
func offset_at(seconds: float) -> float:
	for i in range(1, _times.size()):
		if seconds < _times[i]:
			return lerpf(_offsets[i - 1], _offsets[i], smoothstep(_times[i - 1], _times[i], seconds))
	return _offsets[-1]


## Where strike `i` meets `target` (its current volume), in the attacker's space at its home spot.
func contact_point(i: int, target: HitVolume) -> Vector3:
	return StrikeContact.point(_bases[i], _tips[i], target, _distance, _steps[i])


func _add_strike(at: float, base: Vector3, tip: Vector3, target: HitVolume) -> void:
	strike_times.append(at)
	_bases.append(base)
	_tips.append(tip)
	_steps.append(StrikeContact.step(base, tip, target, _distance))


func _plan_strikes(timing: FigureTiming) -> void:
	var step_in := timing.lunge_in if timing.has_lunge_window() else strike_times[0] - _step_seconds(_steps[0])
	_key(0.0, 0.0)
	_key(clampf(step_in, 0.0, strike_times[0]), 0.0)
	for i in strike_count():
		_key(strike_times[i], _steps[i])
	var step_back := maxf(timing.lunge_out, strike_times[-1])
	_key(step_back, _steps[-1])
	duration = step_back + _step_seconds(_steps[-1])
	if timing.has_lunge_window():
		duration = maxf(timing.duration, step_back + LUNGE_SECONDS)
	_key(duration, 0.0)


func _plan_bump(timing: FigureTiming, own: HitVolume, own_top: float, target: HitVolume) -> void:
	var height := own_top * BUMP_HEIGHT
	_add_strike(0.0, Vector3(0.0, height, 0.0), Vector3(0.0, height, own.front_at(height)), target)
	var seconds := _step_seconds(_steps[0])
	strike_times[0] = timing.impact + seconds
	_key(timing.impact, 0.0)
	_key(strike_times[0], _steps[0])
	duration = strike_times[0] + seconds
	_key(duration, 0.0)


func _key(seconds: float, offset: float) -> void:
	_times.append(seconds)
	_offsets.append(offset)


static func _step_seconds(step: float) -> float:
	return maxf(LUNGE_SECONDS, absf(step) / LUNGE_SPEED)
