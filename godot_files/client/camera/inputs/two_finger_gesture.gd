class_name TwoFingerGesture
extends RefCounted
## Tracks the fingers on the screen and turns the movement of the first two (lowest indices) into steps:
## how their midpoint moved and how their spread scaled. Pure: no Nodes, no input singletons.
## Every step is relative to the fingers' previous positions, so lifting and replacing a finger never jumps.


## One movement of the two-finger pair.
class Step:
	var from_midpoint: Vector2
	var to_midpoint: Vector2
	## New spread / old spread (2 = fingers twice as far apart). 1 when the old spread was under a pixel.
	var scale: float


## Spreads below this (pixels) are too small to measure a pinch from.
const MIN_SPREAD := 1.0

## Finger index -> position, for every finger down.
var _fingers: Dictionary[int, Vector2] = {}


## A finger went down (`pressed`) or up. True exactly when this press made two fingers down.
func touch(index: int, position: Vector2, pressed: bool) -> bool:
	var was_active := is_active()
	if pressed:
		_fingers[index] = position
	else:
		_fingers.erase(index)
	return pressed and not was_active and is_active()


## A finger moved. The pair's step, or null if fewer than two fingers are down or the finger isn't one of
## the pair.
func drag(index: int, position: Vector2) -> Step:
	if not _fingers.has(index):
		return null
	var pair := _pair()
	if pair.size() < 2 or not pair.has(index):
		_fingers[index] = position
		return null
	var a_old := _fingers[pair[0]]
	var b_old := _fingers[pair[1]]
	_fingers[index] = position
	var a_new := _fingers[pair[0]]
	var b_new := _fingers[pair[1]]
	var step := Step.new()
	step.from_midpoint = (a_old + b_old) * 0.5
	step.to_midpoint = (a_new + b_new) * 0.5
	var old_spread := a_old.distance_to(b_old)
	step.scale = 1.0 if old_spread < MIN_SPREAD else a_new.distance_to(b_new) / old_spread
	return step


func is_active() -> bool:
	return _fingers.size() >= 2


func reset() -> void:
	_fingers.clear()


## The two lowest finger indices down (fewer if fewer are down).
func _pair() -> Array[int]:
	var indices: Array[int] = []
	indices.assign(_fingers.keys())
	indices.sort()
	return indices.slice(0, 2)
