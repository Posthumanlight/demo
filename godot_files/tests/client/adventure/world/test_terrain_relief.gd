extends GutTest
## The shape of the land (world-map-view.md §4): flat everywhere but on mountains.

const STYLE := preload("res://client/adventure/world/world_style.tres")
const STEPS := TerrainRelief.STEPS

var _rules := AdventureRules.load_default()
var _generated: AdventureMapDef


func before_all() -> void:
	_generated = WorldGenerator.new(_rules).generate(
			WorldGenRequest.create(WorldGenFixtures.shipped(&"border_duel", _rules), 1)).value.map


func after_all() -> void:
	_generated = null


func _drawn(rows: Array[String]) -> TerrainRelief:
	return TerrainRelief.of(AdventureMapBuilder.new(_rules).features(rows).build(), STYLE)


func _maps() -> Array:
	return [AdventureMapBuilder.doc_example(_rules), AdventureMapBuilder.crossing_example(_rules), _generated]


## Every lattice point of a tile, its edges included, at its height.
func _points(relief: TerrainRelief, cell: Vector2i) -> PackedVector3Array:
	var out := PackedVector3Array()
	for y in STEPS + 1:
		for x in STEPS + 1:
			var at := Vector2(cell) + Vector2(x, y) / STEPS
			out.append(Vector3(at.x, relief.height_at(at), at.y))
	return out


func test_only_mountains_are_not_flat() -> void:
	for map: AdventureMapDef in _maps():
		var relief := TerrainRelief.of(map, STYLE)
		var wrong := 0
		for y in map.size.y:
			for x in map.size.x:
				var cell := Vector2i(x, y)
				var mountain := map.terrain_id_at(cell) == &"mountain"
				wrong += int(relief.is_flat(cell) == mountain)
				if not mountain:
					for point in _points(relief, cell):
						wrong += int(point.y != 0.0)
		assert_eq(wrong, 0, "%s: tiles or points that are not flat" % map.name)


func test_ridges_rise_under_the_cap() -> void:
	var relief := _drawn(["..........", "..^^^^^^..", ".........."])
	var lowest := INF
	var highest := 0.0
	for x in range(3, 7):
		var height := relief.height_at(Vector2(x + 0.5, 1.5))
		lowest = minf(lowest, height)
		highest = maxf(highest, height)
	assert_between(lowest, 0.4, 2.0, "a ridge one tile wide")
	assert_between(highest, lowest, 2.0)
	var rows: Array[String] = []
	for i in 20:
		rows.append("^".repeat(20))
	rows[10] = "^^^^^^^^^^.^^^^^^^^^"
	var massif := _drawn(rows)
	assert_lte(massif.height_at(Vector2(3.5, 3.5)), TerrainRelief.MAX_HEIGHT + 1e-5)
	assert_gt(massif.height_at(Vector2(3.5, 3.5)), 2.0, "deep inside")


func test_a_ridge_has_peaks_and_saddles() -> void:
	var relief := _drawn([".".repeat(40), "^".repeat(40), ".".repeat(40)])
	var heights := []
	for x in 40:
		heights.append(relief.height_at(Vector2(x + 0.5, 1.5)))
	assert_gt(heights.max(), heights.min() * 1.6)


func test_diagonal_neighbours_leave_a_gap() -> void:
	var relief := _drawn(["......", ".^^...", ".^^...", "...^^.", "...^^.", "......"])
	assert_eq(relief.height_at(Vector2(3, 3)), 0.0)
	assert_gt(relief.height_at(Vector2(2, 2)), 0.0)


func test_mountains_respect_the_height_rule() -> void:
	for map: AdventureMapDef in _maps():
		var relief := TerrainRelief.of(map, STYLE)
		var worst := -INF
		for x in map.size.x:
			var north_edge := -TerrainRelief.MARGIN
			for y in range(-TerrainRelief.MARGIN, map.size.y):
				if relief.is_flat(Vector2i(x, y)):
					north_edge = y + 1
				elif y >= 0:
					for point in _points(relief, Vector2i(x, y)):
						worst = maxf(worst, point.y - WorldScale.max_height(point.z - north_edge))
		assert_lte(worst, 1e-4, "%s: height above the rule" % map.name)


func test_lowest_point_around() -> void:
	var relief := _drawn([".....", ".^^^.", ".^^^.", ".^^^.", "....."])
	var middle := Vector2i(10, 10)  # the lattice point in the middle of the map
	var expected := INF
	for y in range(-1, 2):
		for x in range(-1, 2):
			expected = minf(expected, relief.lattice_height(middle.x + x, middle.y + y))
	assert_gt(expected, 0.0)
	assert_eq(relief.lowest_around(middle.x, middle.y), expected)
	assert_eq(relief.lowest_around(-TerrainRelief.MARGIN * STEPS, 3), 0.0, "at the end of the margin")


func test_the_land_goes_on_beyond_the_map() -> void:
	var relief := _drawn(["^^^^", "^..^", "^..^", "^^^^"])
	assert_false(relief.is_flat(Vector2i(-1, -1)))
	assert_gt(relief.height_at(Vector2(-0.5, 1.5)), 0.0)
	assert_eq(relief.height_at(Vector2(-TerrainRelief.MARGIN, 1.5)), 0.0, "and ends at the ground")
	assert_true(relief.is_flat(Vector2i(-TerrainRelief.MARGIN - 1, 1)))
	assert_eq(relief.height_at(Vector2(-50, 90)), 0.0)


func test_same_map_same_relief() -> void:
	var first := TerrainRelief.of(_generated, STYLE)
	var second := TerrainRelief.of(_generated, STYLE)
	var different := 0
	for y in _generated.size.y:
		for x in _generated.size.x:
			var at := Vector2(x + 0.5, y + 0.5)
			different += int(first.height_at(at) != second.height_at(at))
	assert_eq(different, 0)


func test_heights_between_points_follow_the_mesh() -> void:
	var relief := _drawn([".....", ".^^^.", ".^^^.", ".^^^.", "....."])
	# A square between 4 lattice points is two triangles, split from its top right to its bottom left corner.
	var step := 1.0 / STEPS
	var a := relief.height_at(Vector2(2, 2))
	var b := relief.height_at(Vector2(2 + step, 2))
	var c := relief.height_at(Vector2(2, 2 + step))
	var d := relief.height_at(Vector2(2 + step, 2 + step))
	assert_almost_eq(relief.height_at(Vector2(2 + step / 4, 2 + step / 4)), a + (b - a) / 4 + (c - a) / 4, 1e-5)
	assert_almost_eq(relief.height_at(Vector2(2 + step * 0.75, 2 + step * 0.75)), d + (b - d) / 4 + (c - d) / 4, 1e-5)
	assert_almost_eq(relief.height_at(Vector2(2 + step / 2, 2 + step / 2)), (b + c) / 2, 1e-5)
