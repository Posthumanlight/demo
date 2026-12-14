class_name MapGenFeature
extends Resource
## A stamp placed `count` times (a range) by the generator.

@export var stamp: MapGenStamp
@export var count := Vector2i(1, 1)


static func create(p_stamp: MapGenStamp, p_count: Vector2i) -> MapGenFeature:
	var f := MapGenFeature.new()
	f.stamp = p_stamp
	f.count = p_count
	return f


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if stamp == null:
		errors.append("feature has no stamp")
	else:
		errors.append_array(stamp.validate())
	if count.x < 0 or count.x > count.y:
		errors.append("feature count %s must be a non-negative ordered range" % count)
	return errors
