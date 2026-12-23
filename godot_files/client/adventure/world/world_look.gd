class_name WorldLook
extends RefCounted
## Which of its two looks the adventure map wears at a camera distance (docs/strategic design/world-map-view.md §3): the
## 3D look up close, the strategic look from far away. No Nodes.

## The strategic look starts at ENTER and ends below LEAVE. The gap keeps a zoom that hovers there from flickering.
const ENTER := 62.0
const LEAVE := 56.0
## The regions' tint grows from nothing here to its full strength at ENTER, so the switch is not a jump.
const TINT_FROM := 45.0
const FULL_TINT := 0.8

var is_strategic := false

var _distance := 0.0


## Takes the camera's distance; true when the look changed.
func update(distance: float) -> bool:
	_distance = distance
	var strategic := distance >= (LEAVE if is_strategic else ENTER)
	if strategic == is_strategic:
		return false
	is_strategic = strategic
	return true


## How strongly the regions are tinted now.
func region_fill() -> float:
	if is_strategic:
		return FULL_TINT
	return clampf(inverse_lerp(TINT_FROM, ENTER, _distance), 0.0, 1.0) * FULL_TINT
