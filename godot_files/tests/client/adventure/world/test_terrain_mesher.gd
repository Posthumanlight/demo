extends GutTest
## The land as triangles (world-map-view.md §4): as few as possible, without cracks.

const STYLE := preload("res://client/adventure/world/world_style.tres")
const MARGIN := TerrainRelief.MARGIN

var _rules := AdventureRules.load_default()


func _relief(rows: Array[String]) -> TerrainRelief:
	return TerrainRelief.of(AdventureMapBuilder.new(_rules).features(rows).build(), STYLE)


func _whole(size: Vector2i) -> Rect2i:
	return Rect2i(Vector2i.ZERO, size).grow(MARGIN)


func _triangles(arrays: Array) -> int:
	return (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3


## Edge (two rounded points in order) -> number of triangles that use it.
func _edges(arrays: Array) -> Dictionary:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var out := {}
	for t in range(0, index.size(), 3):
		for side in 3:
			var a := Vector3i((points[index[t + side]] * 1000.0).round())
			var b := Vector3i((points[index[t + (side + 1) % 3]] * 1000.0).round())
			var key := [a, b] if a < b else [b, a]
			out[key] = out.get(key, 0) + 1
	return out


func test_flat_land_is_two_triangles_per_tile() -> void:
	var relief := _relief(["....", "....", "...."])
	var land := TerrainMesher.land(relief, Rect2i(0, 0, 4, 3))
	assert_eq(_triangles(land), 4 * 3 * 2)
	for point: Vector3 in land[Mesh.ARRAY_VERTEX]:
		assert_eq(point.y, 0.0)


func test_triangles_face_up() -> void:
	var land := TerrainMesher.land(_relief(["....", ".^^.", ".^^.", "...."]), Rect2i(0, 0, 4, 4))
	var points: PackedVector3Array = land[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = land[Mesh.ARRAY_INDEX]
	var wrong := 0
	for t in range(0, index.size(), 3):
		# Godot's front faces are clockwise.
		var normal := (points[index[t + 2]] - points[index[t]]).cross(points[index[t + 1]] - points[index[t]])
		wrong += int(normal.y <= 0.0)
	assert_eq(wrong, 0)


func test_the_mesh_follows_the_relief() -> void:
	var relief := _relief(["....", ".^^.", ".^^.", "...."])
	var highest := 0.0
	for point: Vector3 in TerrainMesher.land(relief, Rect2i(0, 0, 4, 4))[Mesh.ARRAY_VERTEX]:
		assert_almost_eq(point.y, relief.height_at(Vector2(point.x, point.z)), 1e-5)
		highest = maxf(highest, point.y)
	assert_gt(highest, 0.4)


func test_the_mesh_has_no_cracks() -> void:
	for map: AdventureMapDef in [AdventureMapBuilder.doc_example(_rules), AdventureMapBuilder.crossing_example(_rules)]:
		var area := _whole(map.size)
		var edges := _edges(TerrainMesher.land(TerrainRelief.of(map, STYLE), area))
		var low := area.position * 1000
		var high := area.end * 1000
		var cracks := 0
		for edge: Array in edges:
			var a: Vector3i = edge[0]
			var b: Vector3i = edge[1]
			var outline := (a.x == b.x and a.x in [low.x, high.x]) or (a.z == b.z and a.z in [low.y, high.y])
			cracks += int(edges[edge] != (1 if outline else 2))
		assert_eq(cracks, 0, map.name)


func test_neighbouring_chunks_share_their_edge_points() -> void:
	var map := AdventureMapBuilder.doc_example(_rules)
	var relief := TerrainRelief.of(map, STYLE)
	for x in range(1, map.size.x):
		var sides := [{}, {}]
		for i in 2:
			for point: Vector3 in TerrainMesher.land(relief,
					Rect2i(x - 1 + i, 0, 1, map.size.y))[Mesh.ARRAY_VERTEX]:
				if is_equal_approx(point.x, x):
					sides[i][Vector3i((point * 1000.0).round())] = true
		assert_eq(sides[0], sides[1], "along column %d" % x)


func test_the_shadow_of_mountains_is_coarser() -> void:
	var relief := _relief(["......", ".^^^^.", ".^^^^.", ".^^^^.", "......"])
	var shadow := TerrainMesher.mountain_shadow(relief, Rect2i(0, 0, 6, 5))
	assert_eq(_triangles(shadow), 12 * 2 * 2 * 2, "4 squares per mountain tile, none for flat land")
	for point: Vector3 in shadow[Mesh.ARRAY_VERTEX]:
		assert_lte(point.y, relief.height_at(Vector2(point.x, point.z)) + 1e-5)
	assert_eq(TerrainMesher.mountain_shadow(relief, Rect2i(0, 0, 6, 1)), [], "nothing to draw")


func test_triangle_budget() -> void:
	var world: GeneratedWorld = WorldGenerator.new(_rules).generate(
			WorldGenRequest.create(WorldGenFixtures.shipped(&"four_corners", _rules), 1)).value
	var relief := TerrainRelief.of(world.map, STYLE)
	var count := _triangles(TerrainMesher.land(relief, _whole(world.map.size)))
	gut.p("four_corners seed 1: %d triangles" % count)
	assert_lte(count, 220000)
