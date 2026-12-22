extends GutTest
## Measuring finished maps, and the checks that reject bad ones (strategic-map-generation.md §6). They read only the map,
## so hand-made maps can be measured the same way.

var _rules := AdventureRules.load_default()


func _problems(check: WorldCheck, map: AdventureMapDef, template: WorldTemplate = null) -> PackedStringArray:
	return check.problems(map, WorldMeasurer.measure(map, _rules), template, _rules)


func test_measures_the_crossing_example() -> void:
	# West: control node, entrance (2, 4). East: city, entrance (13, 5). Crossing (6..11, 3..5), centre (8, 4). A step on
	# grass costs 4, a diagonal one 6. Neither region has a control node besides its home.
	var map := AdventureMapBuilder.crossing_example(_rules)
	var metrics := WorldMeasurer.measure(map, _rules)
	assert_eq(metrics.territory_tiles, PackedInt32Array([6 * 7 + 6, 6 * 7 + 6]))
	assert_eq(metrics.starts, [
		{&"nodes": 0, &"crossing": 6 * 4, &"enemy": 10 * 4 + 6, &"tiles": 48, &"value": 0},
		{&"nodes": 0, &"crossing": 4 * 4 + 6, &"enemy": 10 * 4 + 6, &"tiles": 48, &"value": 0}])


func test_nodes_are_the_three_nearest_of_the_region() -> void:
	# The doc example is one region: city B (entrance (14, 6)), control nodes A, C and D, one gold mine.
	var start := WorldMeasurer.measure(AdventureMapBuilder.doc_example(_rules), _rules).starts[0]
	assert_eq(start[&"value"], 1500)
	assert_eq(start[&"nodes"], _cost_from_city(Vector2i(3, 4)) + _cost_from_city(Vector2i(3, 10))
			+ _cost_from_city(Vector2i(15, 10)))
	assert_eq(start[&"crossing"], 0, "no crossing on this map")


func _cost_from_city(to: Vector2i) -> int:
	var map := AdventureMapBuilder.doc_example(_rules)
	var from := PackedInt32Array([map.index(Vector2i(14, 6))])
	return TileSearch.run(map.size, AdventureTravel.enter_costs(map, _rules), from).cost_at(to)


func test_spread_is_relative_to_the_largest_value() -> void:
	var metrics := WorldMetrics.new()
	metrics.starts = [{&"nodes": 80, &"crossing": 50, &"enemy": 10, &"tiles": 1000, &"value": 500},
			{&"nodes": 100, &"crossing": 50, &"enemy": 10, &"tiles": 900, &"value": 500}]
	metrics.compare(_rules.tuning)
	assert_eq(metrics.spreads, {&"nodes": 20, &"crossing": 0, &"enemy": 0, &"tiles": 10, &"value": 0} \
			as Dictionary[StringName, int])
	assert_true(metrics.within_tolerance)
	assert_eq(metrics.worst_excess(_rules.tuning), 0)
	assert_eq(metrics.excess_text(_rules.tuning), "")
	metrics.starts[1][&"tiles"] = 800
	metrics.starts[1][&"value"] = 450
	metrics.compare(_rules.tuning)
	assert_false(metrics.within_tolerance)
	assert_eq(metrics.worst_excess(_rules.tuning), 10, "value: 10 over 0; tiles: 5 over 15")
	assert_eq(metrics.excess_text(_rules.tuning), "tiles 20 % (at most 15 %), value 10 % (at most 0 %)")
	assert_eq(metrics.spread_text(), "nodes 20 %, crossing 0 %, enemy 0 %, tiles 20 %, value 10 %")


func test_structure_check_reports_the_validator() -> void:
	var map := AdventureMapBuilder.crossing_example(_rules)
	assert_eq(_problems(StructureCheck.new(), map), PackedStringArray())
	map.links = []
	assert_eq(_problems(StructureCheck.new(), map),
			PackedStringArray(["territories A and B touch at (8, 3) but are not linked"]))


func test_size_check() -> void:
	# The example's territories have 48 walkable tiles; the targets are 220 and 330.
	assert_eq(_problems(SizeCheck.new(), AdventureMapBuilder.crossing_example(_rules)), PackedStringArray([
		"territory A has 48 walkable tiles, expected about 220", "territory B has 48 walkable tiles, expected about 330"]))


func test_crossing_check() -> void:
	var template := WorldGenFixtures.template([Vector2i(10, 50), Vector2i(90, 50)], [Vector2i(0, 1)])
	var map := AdventureMapBuilder.crossing_example(_rules)
	assert_eq(_problems(CrossingCheck.new(), map, template), PackedStringArray())
	map.guards[0].cell = Vector2i(8, 3)
	assert_eq(_problems(CrossingCheck.new(), map, template),
			PackedStringArray(["the guard of the crossing A-B can be passed"]))
	template.connections[0].crossings = 2
	map.guards[0].cell = Vector2i(8, 4)
	assert_eq(_problems(CrossingCheck.new(), map, template),
			PackedStringArray(["regions 'r0' and 'r1' have 1 crossings, expected 2"]))


func test_content_check() -> void:
	var template := WorldGenFixtures.template([Vector2i(10, 50), Vector2i(90, 50)], [Vector2i(0, 1)])
	var map := AdventureMapBuilder.crossing_example(_rules)
	var problems := _problems(ContentCheck.new(), map, template)
	assert_has(problems, "territory A has 0 resource sites, expected 2")
	assert_has(problems, "territory A has 0 buildings, expected 1 to 2")
	assert_has(problems, "territory B needs a gold_mine")
	assert_eq(problems.size(), 8, "3 categories in both territories, 2 required objects in the city's")
