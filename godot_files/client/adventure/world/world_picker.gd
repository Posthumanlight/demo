class_name WorldPicker
extends RefCounted
## Finds the tile that is seen under a point of the screen, in the 3D look (docs/strategic design/world-map-view.md §5):
## the nearest of the blocks standing on the map and the land with its mountains. Pure math, no physics.

## Steps along a ray between the highest mountain and the ground, in tiles: finer than the relief's lattice.
const STEP := 0.1
const REFINEMENTS := 6

var _map: AdventureMapDef
var _relief: TerrainRelief
## The boxes of everything that stands on the map, and the tile each one means.
var _boxes: Array[AABB] = []
var _cells: Array[Vector2i] = []


func _init(map: AdventureMapDef, rules: AdventureRules, theme: MapMarkerTheme, relief: TerrainRelief) -> void:
	_map = map
	_relief = relief
	var footprints := MapObjectView.footprints(map, rules)
	for key in footprints:
		for footprint: Rect2i in footprints[key]:
			for box in MapBlockMeshes.boxes(theme.style_for(key), footprint.size):
				_boxes.append(AABB(box.position + BoardCoords.cell_corner(footprint.position), box.size))
				_cells.append(footprint.position)


## The tile a ray from the camera meets first, or CellPicker.NO_CELL.
func pick(origin: Vector3, direction: Vector3) -> Vector2i:
	var land: Variant = _land_point(origin, direction)
	var nearest := INF
	var cell := CellPicker.NO_CELL
	if land != null:
		nearest = origin.distance_to(land)
		cell = BoardCoords.world_to_cell(land)
	for i in _boxes.size():
		var hit: Variant = _boxes[i].intersects_ray(origin, direction)
		if hit != null and origin.distance_to(hit) < nearest:
			nearest = origin.distance_to(hit)
			cell = _cells[i]
	return cell if _map.in_bounds(cell) else CellPicker.NO_CELL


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
