class_name FigureTiming
extends RefCounted
## What a figure reports after starting an action, in seconds from now: how long it plays, when it lands
## (impact) and how long event playback should wait. All zero = nothing played (no clip), and the event
## animation applies its generic effect instead.

var duration: float
var impact: float
var wait: float
## A melee attack's strikes, in order: when each lands (seconds from now) and the weapon's line then, in the figure's
## space (front = +Z, board metres). Empty = unknown (the generic bump, MeleeLunge).
var strike_times := PackedFloat32Array()
var strike_bases := PackedVector3Array()
var strike_tips := PackedVector3Array()
## Seconds from now when a melee attacker starts its step toward the target, and its step back (-1 = no window).
var lunge_in := -1.0
var lunge_out := -1.0
## The step toward the target the clip's footwork is made for (ClipSpec.step).
var step := 0.0


func _init(p_duration := 0.0, p_impact := 0.0, p_wait := 0.0) -> void:
	duration = p_duration
	impact = p_impact
	wait = p_wait


static func none() -> FigureTiming:
	return new()


func is_none() -> bool:
	return duration <= 0.0


func add_strike(at: float, base: Vector3, tip: Vector3) -> void:
	strike_times.append(at)
	strike_bases.append(base)
	strike_tips.append(tip)


func strike_count() -> int:
	return strike_times.size()


func has_lunge_window() -> bool:
	return lunge_in >= 0.0 and lunge_out >= 0.0
