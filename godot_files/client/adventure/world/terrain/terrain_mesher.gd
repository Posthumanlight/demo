class_name TerrainMesher
extends RefCounted
## Turns the relief into triangles (world-map-view.md §4). Pure: each function gives the arrays of a mesh surface with
## vertices and indices only, or an empty array when there is nothing to draw. The shader works out the normals.
##
## A flat tile is 2 triangles, a mountain tile a grid of STEPS squares a side. A flat tile beside a mountain is a fan that
## uses all of the mountain's points along their edge: the points lie in one line, but drawing the edge once with and once
## without them would leave pixel-sized cracks.

const STEPS := TerrainRelief.STEPS
## Squares a side of a mountain tile in the mesh that casts its shadow.
const SHADOW_STEPS := 2


## The land in `area` (tiles, at most the relief's margin beyond the map).
static func land(relief: TerrainRelief, area: Rect2i) -> Array:
	var points := PackedVector3Array()
	var index := PackedInt32Array()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			if not relief.is_flat(cell):
				_add_squares(points, index, relief, cell, STEPS)
				continue
			var steep := [not relief.is_flat(cell + Vector2i.UP), not relief.is_flat(cell + Vector2i.RIGHT),
					not relief.is_flat(cell + Vector2i.DOWN), not relief.is_flat(cell + Vector2i.LEFT)]
			if steep.has(true):
				_add_fan(points, index, cell, steep)
			else:
				_add_squares(points, index, relief, cell, 1)
	return _surface(points, index)


## The mountains in `area` with fewer points, to cast their shadows. Each point lies as low as the lowest one around it, so
## that the larger triangles stay inside the mountain and don't darken it.
static func mountain_shadow(relief: TerrainRelief, area: Rect2i) -> Array:
	var points := PackedVector3Array()
	var index := PackedInt32Array()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if not relief.is_flat(Vector2i(x, y)):
				_add_squares(points, index, relief, Vector2i(x, y), SHADOW_STEPS)
	for i in points.size():
		points[i].y = relief.lowest_around(roundi(points[i].x * STEPS), roundi(points[i].z * STEPS))
	return _surface(points, index)


## A tile as squares x squares, each split from its top right to its bottom left corner (as TerrainRelief.height_at).
static func _add_squares(points: PackedVector3Array, index: PackedInt32Array, relief: TerrainRelief, cell: Vector2i,
		squares: int) -> void:
	var first := points.size()
	var stride := STEPS / squares
	for y in squares + 1:
		for x in squares + 1:
			var at := cell * STEPS + Vector2i(x, y) * stride
			points.append(Vector3(at.x / float(STEPS), relief.lattice_height(at.x, at.y), at.y / float(STEPS)))
	for y in squares:
		for x in squares:
			var a := first + y * (squares + 1) + x
			var c := a + squares + 1
			index.append_array([a, a + 1, c, a + 1, c + 1, c])


## A flat tile as triangles around its middle; `steep` tells which sides (north, east, south, west) touch a mountain.
static func _add_fan(points: PackedVector3Array, index: PackedInt32Array, cell: Vector2i, steep: Array) -> void:
	var corners := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var middle := points.size()
	points.append(Vector3(cell.x + 0.5, 0.0, cell.y + 0.5))
	for side in 4:
		var from: Vector2 = corners[side]
		var to: Vector2 = corners[(side + 1) % 4]
		var parts := STEPS if steep[side] else 1
		for i in parts:
			var at := Vector2(cell) + from.lerp(to, i / float(parts))
			points.append(Vector3(at.x, 0.0, at.y))
	var around := points.size() - middle - 1
	for i in around:
		index.append_array([middle, middle + 1 + i, middle + 1 + (i + 1) % around])


static func _surface(points: PackedVector3Array, index: PackedInt32Array) -> Array:
	if index.is_empty():
		return []
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_INDEX] = index
	return out
