class_name MapGenAreaRule
extends Resource
## A rectangle in permille of the map (x, y, w, h), snapped to cells and written with orbit writes, optionally
## varied per map by AreaShaper (procedural-battle-maps.md §5.2).

@export var rect_permille := Rect2i(0, 0, 0, 0)
## Per mille of W: the range the drawn value comes from; it moves BOTH mirrored edges (left and right) outward
## (negative shrinks). x <= y; a single value (x == y) uses no draw.
@export var grow_x := Vector2i.ZERO
## The same for the top and bottom edges, per mille of H.
@export var grow_y := Vector2i.ZERO
## Cells: how far inside and outside the outline the noise may flip cells. 0 = a plain rectangle.
@export var rough_depth := 0
## 0..100: the share of outline cells that flip.
@export var rough_pct := 0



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
	for pair in [["grow_x", grow_x], ["grow_y", grow_y]]:
		var g: Vector2i = pair[1]
		if g.x > g.y:
			errors.append("%s %s must be ordered (min <= max)" % [pair[0], g])
		if g.x < -1000 or g.y > 1000:
			errors.append("%s %s must lie in -1000..1000 permille" % [pair[0], g])
	if rough_pct < 0 or rough_pct > 100:
		errors.append("rough_pct must be 0..100 (got %d)" % rough_pct)
	if rough_depth < 0:
		errors.append("rough_depth must be >= 0 (got %d)" % rough_depth)
	elif rough_depth > 0:
		# A conservative estimate (smallest map, smallest grow value; positive grow beyond the map is clamped at
		# shaping time). AreaShaper also caps the depth per actual size, so a block is never cut through.
		var w_cells := _smallest_map().x * maxi(r.size.x + 2 * grow_x.x, 0) / 1000
		var h_cells := _smallest_map().y * maxi(r.size.y + 2 * grow_y.x, 0) / 1000
		if rough_depth * 2 >= mini(w_cells, h_cells):
			errors.append("rough_depth %d must be less than half the smaller side (%d x %d cells on the smallest map)"
					% [rough_depth, w_cells, h_cells])
	return errors


static func _smallest_map() -> Vector2i:
	return MapSizeClass.size_of(MapSizeClass.SMALL)
