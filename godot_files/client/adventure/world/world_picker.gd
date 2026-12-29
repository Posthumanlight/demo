class_name WorldPicker
extends RefCounted
## Finds the tile that is seen under a point of the screen, in the 3D look (docs/strategic design/world-map-view.md §5):
## the nearest of the blocks standing on the map, the trees and ruins that decorate it and the land with its mountains.
## Pure math, no physics.

## Steps along a ray between the highest mountain and the ground, in tiles: finer than the relief's lattice.
const STEP := 0.1
const REFINEMENTS := 6

var _map: AdventureMapDef
var _relief: TerrainRelief
var _scatter: DecorScatter
var _theme: MapMarkerTheme
## Key (MapPlaces) -> the boxes of all of its kind, and the tile each box means.
var _boxes: Dictionary[StringName, Array] = {}
var _cells: Dictionary[StringName, Array] = {}
var _tallest_prop: float
## Prop id -> TriangleMesh (null without a model), as far as they were needed.
var _shapes: Dictionary[StringName, TriangleMesh] = {}


func _init(map: AdventureMapDef, places: MapPlaces, theme: MapMarkerTheme, relief: TerrainRelief,
		scatter: DecorScatter) -> void:
	_map = map
	_relief = relief
	_scatter = scatter
	_tallest_prop = scatter.tallest()
	_theme = theme
	for key in places.keys():
		set_kind(key, places.areas(key))


## All of one kind now stand here. `style`: what they look like, if somebody draws them differently from the theme.
func set_kind(key: StringName, areas: Array[Rect2i], style: MapMarkerStyle = null) -> void:
	if style == null:
		style = _theme.style_for(key)
	_boxes[key] = []
	_cells[key] = []
	for area in areas:
		for box in MapBlockMeshes.boxes(style, area.size):
			_boxes[key].append(AABB(box.position + BoardCoords.cell_corner(area.position), box.size))
			_cells[key].append(area.position)


## The tile a ray from the camera meets first, or CellPicker.NO_CELL.
func pick(origin: Vector3, direction: Vector3) -> Vector2i:
	var land: Variant = _land_point(origin, direction)
	var nearest := INF
	var cell := CellPicker.NO_CELL
	if land != null:
		nearest = origin.distance_to(land)
		cell = BoardCoords.world_to_cell(land)
	for key in _boxes:
		for i in _boxes[key].size():
			var hit: Variant = (_boxes[key][i] as AABB).intersects_ray(origin, direction)
			if hit != null and origin.distance_to(hit) < nearest:
				nearest = origin.distance_to(hit)
				cell = _cells[key][i]
	for prop in _props_near(origin, direction):
		var distance := _distance_to_prop(prop[0], prop[1], origin, direction)
		if distance < nearest:
			nearest = distance
			cell = BoardCoords.world_to_cell((prop[1] as Transform3D).origin)  # it means the tile it grows on
	return cell if _map.in_bounds(cell) else CellPicker.NO_CELL


## [prop id, transform] of everything that grows where the ray is low enough to meet it. A prop can lean over the edge of
## its tile, so the tiles around count too.
func _props_near(origin: Vector3, direction: Vector3) -> Array:
	var ground: Variant = GroundPlane.intersect(origin, direction)
	if ground == null:
		return []
	var top: Variant = Plane(Vector3.UP, _tallest_prop).intersects_ray(origin, direction)
	var from := BoardCoords.world_to_cell(top if top != null else origin)
	var to := BoardCoords.world_to_cell(ground)
	var placed := _scatter.place(Rect2i(from, Vector2i.ZERO).expand(to).grow_individual(1, 1, 2, 2))
	var out := []
	for prop in placed:
		for place: Transform3D in placed[prop]:
			out.append([prop, place])
	return out


## INF if the ray misses it.
func _distance_to_prop(prop: StringName, place: Transform3D, origin: Vector3, direction: Vector3) -> float:
	if not _shapes.has(prop):
		var mesh := PropLibrary.mesh(prop)
		_shapes[prop] = mesh.generate_triangle_mesh() if mesh != null else null
	if _shapes[prop] == null:
		return INF
	var to_prop := place.affine_inverse()
	var hit := _shapes[prop].intersect_ray(to_prop * origin, (to_prop.basis * direction).normalized())
	return INF if hit.is_empty() else origin.distance_to(place * (hit.position as Vector3))


## Where a ray from above meets a mountain or the ground; null if it never comes down.
func _land_point(origin: Vector3, direction: Vector3) -> Variant:
	var ground: Variant = GroundPlane.intersect(origin, direction)
	if ground == null:
		return null
	# No mountain reaches higher than where this stretch of the ray begins.
	var top: Variant = Plane(Vector3.UP, TerrainRelief.MAX_HEIGHT).intersects_ray(origin, direction)
	var from: Vector3 = top if top != null else origin
	var steps := maxi(ceili(from.distance_to(ground) / STEP), 1)
	var above := from
	for i in range(1, steps + 1):
		var point := from.lerp(ground, i / float(steps))
		if i < steps and point.y <= _height(point):
			for j in REFINEMENTS:
				var middle := above.lerp(point, 0.5)
				if middle.y <= _height(middle):
					point = middle
				else:
					above = middle
			return point
		above = point
	return ground


func _height(point: Vector3) -> float:
	return _relief.height_at(Vector2(point.x, point.z) / BoardCoords.CELL_SIZE)
