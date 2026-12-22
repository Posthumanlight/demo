class_name StrikeContact
extends RefCounted
## Where a melee strike meets its target. Pure math in the attacker's space: it stands on the origin facing +Z, its
## weapon is the line base -> tip at the strike, and the target stands `distance` away on +Z, facing it. Works for any
## weapon length and body size: the step is whatever makes the weapon touch the body.

## How far the weapon sinks into the body, in board metres.
const BITE := 0.05
## A weapon longer than the gap makes the attacker step back, at most this far (it stays on its own cell).
const MAX_STEP_BACK := 0.35
## Closer than this counts as touching.
const TOUCH := 0.002
const MAX_ITERATIONS := 48


## Board metres the attacker steps toward the target (negative: away) for the weapon to sink BITE into it. Moves the
## weapon forward by the remaining gap until it touches. A line that passes beside or over the body goes as far as the
## body's front, so there is always a strike.
static func step(base: Vector3, tip: Vector3, target: HitVolume, distance: float) -> float:
	var travelled := -MAX_STEP_BACK
	var front := distance - target.front_at(tip.y) - tip.z
	if not target.is_empty():
		for i in MAX_ITERATIONS:
			var gap := target.gap(_seen(base, distance, travelled), _seen(tip, distance, travelled))
			if gap <= TOUCH:
				return travelled + BITE
			travelled += gap
			if travelled > distance:
				break
	return maxf(front, -MAX_STEP_BACK) + BITE


## Where the weapon meets the body after `step_taken` (from `step`), in the attacker's space at its home spot. Give it
## the target's current volume to follow its pose.
static func point(base: Vector3, tip: Vector3, target: HitVolume, distance: float, step_taken: float) -> Vector3:
	var travelled := step_taken - BITE
	return _seen(target.touch_point(_seen(base, distance, travelled), _seen(tip, distance, travelled)), distance, 0.0)


## A point of the attacker's space, moved `travelled` forward, in the space of a target facing the attacker (the
## mapping is its own inverse when nothing travelled).
static func _seen(at: Vector3, distance: float, travelled: float) -> Vector3:
	return Vector3(-at.x, at.y, distance - at.z - travelled)
