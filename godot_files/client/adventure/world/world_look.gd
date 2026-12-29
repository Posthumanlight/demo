class_name WorldLook
extends RefCounted
## Which of its two looks the adventure map wears at a camera distance (docs/strategic design/world-map-view.md §3): the
## 3D look up close, the strategic look from far away; and how guards are drawn in the 3D look. No Nodes.

## The strategic look starts at ENTER and ends below LEAVE.
const ENTER := 62.0
const LEAVE := 56.0
## From here on guards are flat icons, and below the second one the units they are: models of all guards in a wide view would
## cost too much, and nobody could tell them apart.
const GUARD_ICONS_ENTER := 40.0
const GUARD_ICONS_LEAVE := 37.0
## The regions' tint grows from nothing here to its full strength at ENTER, so the switch is not a jump.
const TINT_FROM := 45.0
const FULL_TINT := 0.8

var is_strategic: bool:
	get:
		return _strategic.on

var _strategic := DistanceSwitch.new(ENTER, LEAVE)
var _guard_icons := DistanceSwitch.new(GUARD_ICONS_ENTER, GUARD_ICONS_LEAVE)
var _distance := 0.0


## Takes the camera's distance; true when the look changed.
func update(distance: float) -> bool:
	_distance = distance
	_guard_icons.update(distance)
	return _strategic.update(distance)


func shows_guard_models() -> bool:
	return not _guard_icons.on


## How strongly the regions are tinted now.
func region_fill() -> float:
	if is_strategic:
		return FULL_TINT
	return clampf(inverse_lerp(TINT_FROM, ENTER, _distance), 0.0, 1.0) * FULL_TINT
