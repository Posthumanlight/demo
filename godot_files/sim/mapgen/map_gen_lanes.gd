class_name MapGenLanes
extends Resource
## How lanes (the carved routes between the deploy zones) are drawn.

enum Target { OPPOSITE, CENTRE, OBJECTIVES }

## (min, max) lanes; (0, 0) carves none (*open*: the whole map is a lane).
@export var count := Vector2i(1, 1)
@export var width_extra := 0
@export var wiggle := 0
@export var target: Target = Target.OPPOSITE
@export var rough_allowed := true
@export var narrow_lanes_ok := false
## Per mille rows (top 0 .. bottom 1000) of the outermost lanes: lane 0 aims at `lateral.x`, lane n-1 at
## `lateral.y`, the lanes between evenly spaced. (0, 0) keeps the default rows `(2i+1)·H/(2n)`. Otherwise
## `x + y` must be 1000 (the rows are mirror images) and x <= 500; see `row`.
@export var lateral := Vector2i.ZERO


static func create(p_count: Vector2i, p_width_extra: int = 0, p_wiggle: int = 0) -> MapGenLanes:
	var l := MapGenLanes.new()
	l.count = p_count
	l.width_extra = p_width_extra
	l.wiggle = p_wiggle
	return l


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if count.x < 0 or count.x > count.y:
		errors.append("lanes.count %s must be an ordered, non-negative range" % count)
	if width_extra < 0:
		errors.append("lanes.width_extra must be >= 0")
	if wiggle < 0:
		errors.append("lanes.wiggle must be >= 0")
	if target != Target.OPPOSITE:
		errors.append("lane target %s is not supported yet" % target)
	if lateral != Vector2i.ZERO and (lateral.x < 0 or lateral.x > 500 or lateral.x + lateral.y != 1000):
		errors.append("lanes.lateral %s must be (0, 0) or satisfy 0 <= x <= 500 and x + y == 1000" % lateral)
	return errors


## The row lane `lane` of `lane_count` aims at (its exits and waypoints) on a map `height` rows tall.
## Default lateral: `(2i+1)·H/(2n)`. Custom: for the upper half (2i <= n-1) `(H-1)·p/1000` with
## `p = x + (y - x)·i/(n-1)` (p = 500 for one lane); a lane of the lower half is the image row
## `H - 1 - row(n-1-i)`, so integer rounding never breaks the POINT pairing of lane i with lane n-1-i.
func row(lane: int, lane_count: int, height: int) -> int:
	if lateral == Vector2i.ZERO:
		return (2 * lane + 1) * height / (2 * lane_count)
	if 2 * lane > lane_count - 1:
		return height - 1 - row(lane_count - 1 - lane, lane_count, height)
	var permille := 500
	if lane_count > 1:
		permille = lateral.x + (lateral.y - lateral.x) * lane / (lane_count - 1)
	return (height - 1) * permille / 1000
