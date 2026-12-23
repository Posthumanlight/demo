extends GutTest
## The map as a graph of regions, cities, control nodes and links (strategic-map-generation.md §8).

var _rules := AdventureRules.load_default()


func _model(map: AdventureMapDef) -> MapGraphModel:
	return MapGraphModel.from_map(map, _rules)


## "0-1" for every edge, sorted.
func _edges(model: MapGraphModel) -> Array:
	var out := model.edges.map(func(edge: MapGraphModel.Edge) -> String: return "%d-%d" % [edge.from, edge.to])
	out.sort()
	return out


func test_doc_example() -> void:
	var model := _model(AdventureMapBuilder.doc_example(_rules))
	assert_eq(model.nodes.map(func(node: MapGraphModel.MapNode) -> bool: return node.is_city),
			[false, false, false, true], "only D is a city")
	assert_eq(model.nodes[3].position, Vector2(17.5, 10.5), "the middle of the city")
	assert_eq(model.nodes[0].position, Vector2(4.0, 3.0))
	assert_eq(_edges(model), ["0-1", "0-2", "1-3", "2-3"], "A-B, A-C, B-D, C-D; neither A-D nor B-C")
	assert_false(model.edges.any(func(edge: MapGraphModel.Edge) -> bool: return edge.is_crossing))


func test_crossings_go_through_their_corridor() -> void:
	var model := _model(AdventureMapBuilder.crossing_example(_rules))
	assert_eq(model.edges.size(), 1)
	assert_true(model.edges[0].is_crossing)
	assert_eq(model.edges[0].via, Vector2(8.5, 4.5), "the middle of the centre tile")
	assert_eq(model.edges[0].guard_strength, 600)


func test_an_unguarded_crossing_has_no_strength() -> void:
	var map := AdventureMapBuilder.crossing_example(_rules)
	map.guards.clear()
	map.links[0].guard_id = 0
	assert_eq(_model(map).edges[0].guard_strength, 0)


func test_regions_have_a_name_a_middle_and_a_player() -> void:
	var labels := _model(AdventureMapBuilder.crossing_example(_rules)).region_labels
	assert_eq(labels.map(func(label: MapGraphModel.RegionLabel) -> Array: return [label.name, label.start_slot]),
			[["West", 1], ["East", 2]])


func test_region_names_lie_on_their_own_land_beside_the_nodes() -> void:
	for map: AdventureMapDef in [AdventureMapBuilder.crossing_example(_rules), AdventureMapBuilder.doc_example(_rules)]:
		var model := _model(map)
		for region in map.regions.size():
			var at := model.region_labels[region].position
			var owner := map.territory_at(Vector2i(at.floor()))
			assert_ne(owner, AdventureMapDef.NO_TERRITORY)
			assert_eq(map.territories[owner].region, region)
			for node in model.nodes:
				assert_false(MapGraphModel.label_box(model.region_labels[region], map.size).has_point(node.position))


func test_region_names_do_not_cover_nodes_on_generated_maps() -> void:
	for seed_value in 3:
		var map: AdventureMapDef = WorldGenerator.new(_rules).generate(
				WorldGenRequest.create(WorldGenFixtures.shipped(&"border_duel", _rules), seed_value)).value.map
		var model := _model(map)
		for label in model.region_labels:
			var box := MapGraphModel.label_box(label, map.size)
			for node in model.nodes:
				assert_false(box.has_point(node.position), "%s covers the node at %s" % [label.name, node.position])


func test_the_view_draws_the_model() -> void:
	var view: MapGraphView = add_child_autofree(MapGraphView.new())
	view.build(_model(AdventureMapBuilder.crossing_example(_rules)), preload("res://client/adventure/map_marker_theme.tres"))
	assert_eq(view.texts(), ["West\nPlayer 1", "East\nPlayer 2", "600"])
	view.build(_model(AdventureMapBuilder.doc_example(_rules)), preload("res://client/adventure/map_marker_theme.tres"))
	assert_eq(view.texts(), ["R 2\nPlayer 1"], "open links carry no number, and the old map is gone")
