extends GutTest
## The whole adventure map on screen (world-map-view.md §3): it builds, switches its looks and answers taps.

var _rules := AdventureRules.load_default()


func _view(map: AdventureMapDef) -> WorldMapView:
	var view: WorldMapView = add_child_autofree(WorldMapView.new())
	view.build(map, _rules)
	return view


func _part(view: WorldMapView, part: String) -> Node3D:
	return view.get_node(part) as Node3D


func _nodes(view: Node) -> int:
	return view.find_children("*", "", true, false).size()


func _sun(view: WorldMapView) -> DirectionalLight3D:
	return view.find_children("*", "DirectionalLight3D", true, false)[0]


func test_starts_in_3d() -> void:
	var view := _view(AdventureMapBuilder.doc_example(_rules))
	assert_false(view.is_strategic())
	assert_true(_part(view, "Objects").visible and _part(view, "Decor").visible)
	assert_false(_part(view, "Graph").visible)


func test_zooming_out_switches_the_look() -> void:
	var view := _view(AdventureMapBuilder.doc_example(_rules))
	watch_signals(view)
	for distance: float in [20.0, 50.0, 61.0, 63.0, 200.0]:
		view.set_view_distance(distance)
	assert_true(view.is_strategic())
	assert_signal_emit_count(view, "look_changed", 1)
	assert_signal_emitted_with_parameters(view, "look_changed", [true])
	assert_false(_part(view, "Objects").visible or _part(view, "Decor").visible)
	assert_true(_part(view, "Graph").visible)
	assert_eq((view.get_node("Overlay") as MapOverlayView).region_fill, WorldLook.FULL_TINT)
	view.set_view_distance(30.0)
	assert_false(view.is_strategic())
	assert_true(_part(view, "Objects").visible)
	assert_eq((view.get_node("Overlay") as MapOverlayView).region_fill, 0.0)


func test_shadows_reach_as_far_as_the_camera_sees() -> void:
	var view := _view(AdventureMapBuilder.doc_example(_rules))
	view.set_view_distance(20.0)
	var near := _sun(view).directional_shadow_max_distance
	assert_gt(near, 20.0)
	view.set_view_distance(40.0)
	assert_almost_eq(_sun(view).directional_shadow_max_distance, near * 2.0, 0.01)


func test_a_new_map_keeps_the_grid() -> void:
	var view := _view(AdventureMapBuilder.doc_example(_rules))
	view.show_grid = false
	view.build(AdventureMapBuilder.crossing_example(_rules), _rules)
	assert_eq((view.get_node("Overlay") as MapOverlayView).shader_value(&"show_grid"), false)


## Between the two switch distances a look stays as it is, so a small map after a large one would never leave the
## strategic look.
func test_a_new_map_starts_in_3d() -> void:
	var view := _view(AdventureMapBuilder.doc_example(_rules))
	view.set_view_distance(100.0)
	watch_signals(view)
	view.build(AdventureMapBuilder.crossing_example(_rules), _rules)
	assert_signal_emitted_with_parameters(view, "look_changed", [false])
	view.set_view_distance(58.0)
	assert_false(view.is_strategic())
	assert_true(_part(view, "Objects").visible)
	view.build(AdventureMapBuilder.doc_example(_rules), _rules)
	view.set_view_distance(58.0)
	view.set_view_distance(100.0)
	assert_true(view.is_strategic())


func test_rebuild_replaces_everything() -> void:
	var view := _view(AdventureMapBuilder.doc_example(_rules))
	var before := _nodes(view)
	view.build(AdventureMapBuilder.crossing_example(_rules), _rules)
	view.build(AdventureMapBuilder.doc_example(_rules), _rules)
	assert_eq(_nodes(view), before)


func test_picks_by_the_look() -> void:
	var map := AdventureMapBuilder.doc_example(_rules)
	var view := _view(map)
	assert_eq((add_child_autofree(WorldMapView.new()) as WorldMapView).pick(null, Vector2.ZERO), CellPicker.NO_CELL,
			"no map yet")
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.look_at_from_position(Vector3(17.5, 15.0, 22.0), Vector3(17.5, 0.0, 10.0))
	var keep := camera.unproject_position(Vector3(17.5, 3.3, 9.9))
	assert_eq(map.object_at(view.pick(camera, keep), _rules).def_id, &"city")
	view.set_view_distance(100.0)
	assert_eq(view.pick(camera, keep), CellPicker.pick_in(camera, keep, map.size), "the flat ground of the strategic look")
	assert_null(map.object_at(view.pick(camera, keep), _rules))


func test_largest_map_builds_in_time() -> void:
	var features: Array[String] = []
	var land: Array[String] = []
	for y in AdventureMapDef.MAX_SIZE:
		var row := ""
		for x in AdventureMapDef.MAX_SIZE:
			row += "^" if (x / 6 + y / 6) % 3 == 0 and x + y > 20 else ("~" if (x / 8 + y / 5) % 7 == 0 and x + y > 20 else ".")
		features.append(row)
		land.append("A".repeat(AdventureMapDef.MAX_SIZE))
	var map := AdventureMapBuilder.new(_rules).features(features).territories(land).region(&"home", "A", 1) \
			.object(&"control_node", Vector2i(3, 3)).build()
	var started := Time.get_ticks_msec()
	_view(map)
	var took := Time.get_ticks_msec() - started
	gut.p("192x192 built in %d ms" % took)
	assert_lt(took, 5000)
