class_name MeleeLunge
extends RefCounted
## How a melee attacker steps toward its target: how far, and when to step in, strike and step back (seconds from
## the attack's start). Pure math over a FigureTiming; AttackAnimation plays it.
##   - Generic (the figure reports no lunge window, e.g. a block): step in at the impact, strike at the peak, step
##     straight back; the step is LUNGE_SHARE of the distance (or closes the reach gap when a reach is known).
##   - Synced (the clip declares lunge_in / lunge_out): step in at lunge_in, strike at the clip's impact, step back
##     at lunge_out (never before the strike).
## A known reach steps just far enough that the weapon sinks BITE into the target's body (docs/art/unit-models.md).

const LUNGE_SECONDS := 0.14
## The generic step: share of the centre-to-centre distance.
const LUNGE_SHARE := 0.35
## How far a weapon with a known reach goes into the target's body, in board metres.
const BITE := 0.05
## The step never closes more than this share of the distance, so figures never overlap.
const MAX_SHARE := 0.6

var step_in_at := 0.0
var strike_at := 0.0
var step_out_at := 0.0
## Where the attacker stands at the peak of the step.
var peak := Vector3.ZERO


## Board metres the attacker steps toward a target `distance` away whose body has `target_radius`. `reach`
## (board metres, 0 = unknown) is how far the attacker's weapon gets from its centre at the strike.
static func advance(distance: float, reach: float, target_radius: float) -> float:
	if reach <= 0.0:
		return distance * LUNGE_SHARE
	return clampf(distance - target_radius - reach + BITE, 0.0, distance * MAX_SHARE)


static func plan(timing: FigureTiming, home: Vector3, target: Vector3, target_radius: float) -> MeleeLunge:
	var lunge: MeleeLunge = new()
	var offset := target - home
	offset.y = 0.0
	var distance := offset.length()
	lunge.peak = home
	if distance > 0.001:
		lunge.peak = home + offset / distance * advance(distance, timing.reach, target_radius)
	if timing.has_lunge_window():
		lunge.step_in_at = timing.lunge_in
		lunge.strike_at = timing.impact
		lunge.step_out_at = maxf(timing.lunge_out, timing.impact)
	else:
		lunge.step_in_at = maxf(timing.impact, 0.0)
		lunge.strike_at = lunge.step_in_at + LUNGE_SECONDS
		lunge.step_out_at = lunge.strike_at
	return lunge
