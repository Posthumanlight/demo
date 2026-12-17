class_name FigureTiming
extends RefCounted
## What a figure reports after starting an action, in seconds from now: how long it plays, when it lands
## (impact) and how long event playback should wait. All zero = nothing played (no clip), and the event
## animation applies its generic effect instead.

var duration: float
var impact: float
var wait: float


func _init(p_duration := 0.0, p_impact := 0.0, p_wait := 0.0) -> void:
	duration = p_duration
	impact = p_impact
	wait = p_wait


static func none() -> FigureTiming:
	return new()


func is_none() -> bool:
	return duration <= 0.0
