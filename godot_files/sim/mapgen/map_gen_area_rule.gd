class_name MapGenAreaRule
extends Resource
## A rectangle in permille of the map (x, y, w, h), snapped to cells and written with orbit writes.

@export var rect_permille := Rect2i(0, 0, 0, 0)


static func create(p_rect: Rect2i) -> MapGenAreaRule:
	var r := MapGenAreaRule.new()
	r.rect_permille = p_rect
	return r


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var r := rect_permille
	if r.position.x < 0 or r.position.y < 0 or r.size.x < 0 or r.size.y < 0 \
			or r.position.x + r.size.x > 1000 or r.position.y + r.size.y > 1000:
		errors.append("area rect %s must lie inside 0..1000 permille" % r)
	return errors
