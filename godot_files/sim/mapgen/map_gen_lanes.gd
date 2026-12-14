class_name MapGenLanes
extends Resource
## How lanes (the carved routes between the deploy zones) are drawn.

enum Target { OPPOSITE, CENTRE, OBJECTIVES }

@export var count := Vector2i(1, 1)
@export var width_extra := 0
@export var wiggle := 0
@export var target: Target = Target.OPPOSITE
@export var rough_allowed := true
@export var narrow_lanes_ok := false


static func create(p_count: Vector2i, p_width_extra: int = 0, p_wiggle: int = 0) -> MapGenLanes:
	var l := MapGenLanes.new()
	l.count = p_count
	l.width_extra = p_width_extra
	l.wiggle = p_wiggle
	return l


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if count.x < 1 or count.x > count.y:
		errors.append("lanes.count %s must be an ordered range of at least 1" % count)
	if width_extra < 0:
		errors.append("lanes.width_extra must be >= 0")
	if wiggle < 0:
		errors.append("lanes.wiggle must be >= 0")
	if target != Target.OPPOSITE:
		errors.append("lane target %s is not supported yet" % target)
	return errors
