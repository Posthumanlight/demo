class_name MapGenChokes
extends Resource
## Chokepoint barriers across lanes.

## Barriers per lane.
@export var per_lane := 0
## Gap width range drawn per barrier.
@export var width := Vector2i(1, 1)
## The middle lane's gap is at least max_footprint wide, so big units keep one way through.
@export var keep_big_route := false


static func create(p_per_lane: int, p_width: Vector2i, p_keep_big_route: bool = false) -> MapGenChokes:
	var c := MapGenChokes.new()
	c.per_lane = p_per_lane
	c.width = p_width
	c.keep_big_route = p_keep_big_route
	return c


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if per_lane < 0:
		errors.append("chokes.per_lane must be >= 0")
	if width.x < 1 or width.x > width.y:
		errors.append("chokes.width %s must be an ordered range of at least 1" % width)
	return errors
