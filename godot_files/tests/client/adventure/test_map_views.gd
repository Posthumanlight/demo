extends GutTest
## The tile view of an adventure map: markers for objects and guards, the overlay with territory and region borders
## (strategic-map-generation.md §8).

const THEME := preload("res://client/adventure/map_marker_theme.tres")

var _rules := AdventureRules.load_default()


func _markers(map: AdventureMapDef, theme := THEME) -> MapMarkerView:
	var view: MapMarkerView = add_child_autofree(MapMarkerView.new())
	view.build(map, _rules, theme)
	return view


func _overlay(map: AdventureMapDef) -> MapOverlayView:
	var view: MapOverlayView = add_child_autofree(MapOverlayView.new())
	view.build(map, THEME)
	return view


func test_theme_covers_every_object_and_the_guard() -> void:
	var keys: Array[StringName] = _rules.object_ids()
	keys.append(MapMarkerTheme.GUARD)
	for key in keys:
		assert_true(THEME.has_style(key), "a marker for '%s'" % key)
		assert_ne(THEME.style_for(key).letter, "", key)
	assert_eq(THEME.styles.size(), keys.size(), "no style without an object")
	var looks := {}
	for style in THEME.styles:
		looks[[style.shape, style.letter]] = true
	assert_eq(looks.size(), keys.size(), "no two markers look the same")


func test_unknown_objects_get_the_fallback_marker() -> void:
	assert_false(THEME.has_style(&"spaceship"))
	assert_eq(THEME.style_for(&"spaceship"), THEME.fallback)


func test_marker_counts_match_the_map() -> void:
	var view := _markers(AdventureMapBuilder.doc_example(_rules))
	assert_eq(view.count(&"city"), 1)
	assert_eq(view.count(&"control_node"), 3)
	assert_eq(view.count(&"gold_mine"), 1)
	assert_eq(view.count(MapMarkerTheme.GUARD), 1)
	assert_eq(view.count(&"farm"), 0)
	assert_eq(view.get_child_count(), 4 * 2, "one draw call for the shapes and one for the letters of each kind")


func test_markers_stand_on_the_middle_of_the_footprint() -> void:
	var view := _markers(AdventureMapBuilder.doc_example(_rules))
	# Gold mine: 2x1 tiles from (16, 2). City: 5x5 from (15, 8). Guard on the tile (22, 8).
	for expected: Array in [[&"gold_mine", Vector2(17.0, 2.5)], [&"city", Vector2(17.5, 10.5)],
			[MapMarkerTheme.GUARD, Vector2(22.5, 8.5)]]:
		var at := view.position_of(expected[0], 0)
		assert_eq(Vector2(at.x, at.z), expected[1], expected[0])


func test_an_icon_replaces_the_letter() -> void:
	var theme: MapMarkerTheme = THEME.duplicate(true)
	var icon := ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	theme.style_for(&"city").icon = icon
	var top := _markers(AdventureMapBuilder.doc_example(_rules), theme).top_mesh(&"city")
	assert_is(top, PlaneMesh)
	assert_eq((top.surface_get_material(0) as StandardMaterial3D).albedo_texture, icon)


func test_overlay_image_encodes_territory_and_region() -> void:
	var image := _overlay(AdventureMapBuilder.crossing_example(_rules)).cells_image()
	assert_eq(image.get_size(), Vector2i(20, 9))
	# Red: territory + 1, green: region + 1, blue: walkable.
	assert_eq(image.get_pixel(2, 1), Color8(1, 1, 255), "A in the west")
	assert_eq(image.get_pixel(12, 1), Color8(2, 2, 255), "B in the east")
	assert_eq(image.get_pixel(8, 1), Color8(1, 1, 0), "a ridge belongs to the nearest land")
	assert_eq(image.get_pixel(9, 1), Color8(2, 2, 0))


func test_grid_can_be_turned_off() -> void:
	var view := _overlay(AdventureMapBuilder.doc_example(_rules))
	assert_true(view.show_grid, "on by default")
	assert_eq(view.shader_value(&"show_grid"), true)
	view.show_grid = false
	assert_eq(view.shader_value(&"show_grid"), false)
	view.build(AdventureMapBuilder.crossing_example(_rules), THEME)
	assert_eq(view.shader_value(&"show_grid"), false, "a new map keeps the choice")


func test_rebuild_replaces_the_old_map() -> void:
	var view := _markers(AdventureMapBuilder.doc_example(_rules))
	view.build(AdventureMapBuilder.crossing_example(_rules), _rules, THEME)
	assert_eq([view.count(&"control_node"), view.count(&"gold_mine"), view.get_child_count()], [1, 0, 3 * 2])
	var overlay := _overlay(AdventureMapBuilder.doc_example(_rules))
	overlay.region_fill = 0.7
	overlay.build(AdventureMapBuilder.crossing_example(_rules), THEME)
	assert_eq(overlay.cells_image().get_size(), Vector2i(20, 9))
	assert_eq(overlay.get_child_count(), 1)
	assert_eq(overlay.region_fill, 0.7, "kept")


func test_ground_picture_from_a_map() -> void:
	var map := AdventureMapBuilder.doc_example(_rules)
	var palette: TerrainPalette = load("res://client/adventure/terrain_palette.tres")
	for id in _rules.terrain_ids():
		assert_true(palette.colors.has(id), "a colour for '%s'" % id)
	var image := TerrainMap.from_layer(map.size, map.terrain, map.terrain_ids, palette)
	assert_eq(image.get_size(), map.size)
	for expected: Array in [[Vector2i(1, 1), &"grass"], [Vector2i(0, 0), &"mountain"], [Vector2i(4, 6), &"road"]]:
		var pixel := image.get_pixelv(expected[0])
		var color := palette.color_for(expected[1])
		assert_almost_eq(Vector3(pixel.r, pixel.g, pixel.b), Vector3(color.r, color.g, color.b), Vector3.ONE / 255.0,
				String(expected[1]))
	var ground: GroundView = add_child_autofree(GroundView.new())
	ground.build_image(image, Color.BLACK, 10)
	assert_eq(ground.board_cells, map.size)


func test_cell_rects_and_picking_by_size() -> void:
	assert_eq(BoardCoords.cells_rect(Vector2i(24, 12)), Rect2(0, 0, 24, 12))
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.look_at_from_position(Vector3(5.5, 10, 2.5), Vector3(5.5, 0, 2.5), Vector3.FORWARD)
	var middle := camera.get_viewport().get_visible_rect().size / 2.0
	assert_eq(CellPicker.pick_in(camera, middle, Vector2i(24, 12)), Vector2i(5, 2))
	assert_eq(CellPicker.pick_in(camera, middle, Vector2i(5, 5)), CellPicker.NO_CELL, "outside a smaller map")
