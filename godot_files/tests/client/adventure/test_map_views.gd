extends GutTest
## The overlay of an adventure map: grid, territories, regions.

const THEME := preload("res://client/adventure/map_marker_theme.tres")

var _rules := AdventureRules.load_default()


func _overlay(map: AdventureMapDef) -> MapOverlayView:
	var view: MapOverlayView = add_child_autofree(MapOverlayView.new())
	view.build(map, THEME)
	return view


func test_overlay_image_encodes_territory_and_region() -> void:
	var image := _overlay(AdventureMapBuilder.crossing_example(_rules)).cells_image()
	assert_eq(image.get_size(), Vector2i(20, 9))
	# Red: territory + 1, green: region + 1, blue: walkable.
	assert_eq(image.get_pixel(2, 1), Color8(1, 1, 255), "A in the west")
	assert_eq(image.get_pixel(12, 1), Color8(2, 2, 255), "B in the east")
	assert_eq(image.get_pixel(8, 1), Color8(1, 1, 0), "a ridge belongs to the nearest land")
	assert_eq(image.get_pixel(9, 1), Color8(2, 2, 0))


func test_borders_are_full_at_the_tint_of_the_strategic_look() -> void:
	var view: MapOverlayView = add_child_autofree(MapOverlayView.new())
	assert_eq(view.region_fill, 0.0, "no tint until the camera's distance is known")
	assert_eq(view.shader_value(&"region_fill"), 0.0)
	assert_eq(view.shader_value(&"full_fill"), WorldLook.FULL_TINT)


func test_grid_can_be_turned_off() -> void:
	var view := _overlay(AdventureMapBuilder.doc_example(_rules))
	assert_true(view.show_grid, "on by default")
	assert_eq(view.shader_value(&"show_grid"), true)
	view.show_grid = false
	assert_eq(view.shader_value(&"show_grid"), false)
	view.build(AdventureMapBuilder.crossing_example(_rules), THEME)
	assert_eq(view.shader_value(&"show_grid"), false, "a new map keeps the choice")


func test_rebuild_replaces_the_old_map() -> void:
	var overlay := _overlay(AdventureMapBuilder.doc_example(_rules))
	overlay.region_fill = 0.7
	overlay.build(AdventureMapBuilder.crossing_example(_rules), THEME)
	assert_eq(overlay.cells_image().get_size(), Vector2i(20, 9))
	assert_eq(overlay.get_child_count(), 1)
	assert_eq(overlay.region_fill, 0.7, "kept")


func test_cell_rects_and_picking_by_size() -> void:
	assert_eq(BoardCoords.cells_rect(Vector2i(24, 12)), Rect2(0, 0, 24, 12))
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.look_at_from_position(Vector3(5.5, 10, 2.5), Vector3(5.5, 0, 2.5), Vector3.FORWARD)
	var middle := camera.get_viewport().get_visible_rect().size / 2.0
	assert_eq(CellPicker.pick_in(camera, middle, Vector2i(24, 12)), Vector2i(5, 2))
	assert_eq(CellPicker.pick_in(camera, middle, Vector2i(5, 5)), CellPicker.NO_CELL, "outside a smaller map")
