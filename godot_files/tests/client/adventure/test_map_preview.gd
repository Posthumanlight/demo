extends GutTest
## The map preview screen: generate, look, tap, save and open (strategic-map-generation.md §8).

const SCENE := preload("res://client/adventure/map_preview.tscn")
const MAPS_DIR := "user://test_preview_maps"

var preview: MapPreview
var _rules := AdventureRules.load_default()


func before_each() -> void:
	_clear_maps()
	preview = SCENE.instantiate()
	preview.maps_dir = MAPS_DIR
	add_child_autofree(preview)
	await wait_process_frames(2)


func after_all() -> void:
	_clear_maps()
	DirAccess.remove_absolute(MAPS_DIR)


func _clear_maps() -> void:
	for file in DirAccess.get_files_at(MAPS_DIR) if DirAccess.dir_exists_absolute(MAPS_DIR) else PackedStringArray():
		DirAccess.remove_absolute(MAPS_DIR.path_join(file))


func _hud() -> MapPreviewHud:
	return preview.get_node("Hud") as MapPreviewHud


func _camera() -> Camera3D:
	return preview.get_node("Camera3D") as Camera3D


func _button(text: String) -> Button:
	for button: Button in _hud().find_children("*", "Button", true, false):
		if button.text == text:
			return button
	fail_test("no button '%s'" % text)
	return null


func _wait_for_job() -> void:
	for i in 3000:
		if not preview.is_busy():
			return
		await wait_process_frames(1)
	fail_test("the generator never finished")


func _show_doc_example() -> void:
	preview.show_map(AdventureMapBuilder.doc_example(_rules))
	await wait_process_frames(1)


## A left press at one place and a release at another; `between` runs before the release.
func _press(from: Vector2, to: Vector2, between := Callable()) -> void:
	for pressed: bool in [true, false]:
		if not pressed and between.is_valid():
			between.call()
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = from if pressed else to
		preview._unhandled_input(event)


func test_generate_shows_a_map() -> void:
	assert_null(preview.map)
	_hud().select_template(&"border_duel")
	_hud().set_map_seed(3)
	_button("Generate").pressed.emit()
	assert_true(preview.is_busy())
	assert_true(_button("Generating…").disabled)
	await _wait_for_job()
	assert_eq([preview.map.template_id, preview.map.seed], [&"border_duel", 3])
	assert_eq((preview.get_node("Markers") as MapMarkerView).count(&"city"), 3)
	assert_eq((preview.get_node("Overlay") as MapOverlayView).cells_image().get_size(), preview.map.size)
	assert_eq((preview.get_node("Ground") as GroundView).board_cells, preview.map.size)
	assert_string_contains(_hud().status_text(), "Border Duel")
	assert_false(_button("Generate").disabled)


func test_second_generate_is_ignored_while_busy() -> void:
	watch_signals(preview.get_node("Job"))
	preview.generate(&"border_duel", 1)
	preview.generate(&"border_duel", 2)
	await _wait_for_job()
	await wait_process_frames(5)
	assert_eq(preview.map.seed, 1)
	assert_signal_emit_count(preview.get_node("Job"), "finished", 1)


func test_leaving_while_generating_is_safe() -> void:
	var other: MapPreview = SCENE.instantiate()
	add_child(other)
	await wait_process_frames(1)
	other.generate(&"four_corners", 1)
	assert_true(other.is_busy())
	await wait_process_frames(2)
	var before := Time.get_ticks_msec()
	other.free()
	assert_lt(Time.get_ticks_msec() - before, 3000, "the job stops at its next step instead of finishing the map")
	await wait_process_frames(3)


func test_a_template_that_fails_shows_why() -> void:
	await _show_doc_example()
	var shown := preview.map
	var template := WorldGenFixtures.template([Vector2i(5, 5), Vector2i(95, 95)], [Vector2i(0, 1)])
	template.regions[1].theme = &"moon"
	preview.templates[&"test"] = template
	preview.generate(&"test", 1)
	await _wait_for_job()
	assert_string_contains(_hud().status_text(), "unknown theme 'moon'")
	assert_eq(preview.map, shown, "the old map stays")


func test_toggle_switches_views_and_keeps_the_camera() -> void:
	await _show_doc_example()
	var rig := preview.get_node("CameraRig") as CameraRig
	rig.zoom_at(-0.4, Vector2(50, 50))
	rig.snap()
	var camera_at := _camera().global_transform
	assert_true((preview.get_node("Markers") as Node3D).visible)
	assert_false((preview.get_node("Graph") as Node3D).visible)
	var tint := (preview.get_node("Overlay") as MapOverlayView).region_fill
	_button("View: Tiles").pressed.emit()
	assert_false((preview.get_node("Markers") as Node3D).visible)
	assert_true((preview.get_node("Graph") as Node3D).visible)
	assert_gt((preview.get_node("Overlay") as MapOverlayView).region_fill, tint)
	assert_eq(_camera().global_transform, camera_at)
	_button("View: Global").pressed.emit()
	assert_true((preview.get_node("Markers") as Node3D).visible)
	assert_eq((preview.get_node("Overlay") as MapOverlayView).region_fill, tint)


func test_tap_shows_info_but_a_drag_or_pinch_does_not() -> void:
	await _show_doc_example()
	var mine := _camera().unproject_position(BoardCoords.cell_center(Vector2i(17, 2)))
	_press(mine, mine + Vector2(60, 0))
	assert_eq(_hud().info_text(), "", "a drag")
	var rig := preview.get_node("CameraRig") as CameraRig
	_press(mine, mine, func() -> void: rig.gesture_started.emit())
	assert_eq(_hud().info_text(), "", "a pinch")
	_press(mine, mine)
	assert_string_starts_with(_hud().info_text(), "Gold mine\n")
	var outside := _camera().unproject_position(Vector3(-5, 0, 5))
	_press(outside, outside)
	assert_eq(_hud().info_text(), "", "off the map")


func test_tapping_without_a_map_does_nothing() -> void:
	_press(Vector2(20, 20), Vector2(20, 20))
	assert_eq(_hud().info_text(), "")
	assert_true(_button("Save").disabled, "nothing to save yet")


func test_save_then_open_shows_the_same_map() -> void:
	await _show_doc_example()
	preview.map.template_id = &"doc"
	preview.map.seed = -7
	var saved := AdventureMapCodec.content_hash(preview.map)
	_button("Save").pressed.emit()
	assert_eq(_hud().saved_names(), PackedStringArray(["doc_-7"]))
	assert_string_contains(_hud().status_text(), "Saved doc_-7")
	preview.show_map(AdventureMapBuilder.crossing_example(_rules))
	_hud().select_saved("doc_-7")
	_button("Open").pressed.emit()
	assert_eq(AdventureMapCodec.content_hash(preview.map), saved)


## A map file from someone else may name any template.
func test_saving_stays_in_the_maps_folder() -> void:
	var map := AdventureMapBuilder.doc_example(_rules)
	map.template_id = &"../escaped"
	map.seed = 7
	preview.show_map(map)
	preview.save_map()
	assert_false(FileAccess.file_exists("user://escaped_7.mwmap"), "nothing outside the folder")
	assert_eq(DirAccess.get_files_at(MAPS_DIR).size(), 1, "one file in the folder")


func test_opening_a_bad_file_shows_the_error() -> void:
	await _show_doc_example()
	var shown := preview.map
	DirAccess.make_dir_recursive_absolute(MAPS_DIR)
	FileAccess.open(MAPS_DIR.path_join("broken.mwmap"), FileAccess.WRITE).store_string("not a map")
	preview.open_map("broken")
	assert_eq(preview.map, shown)
	assert_string_starts_with(_hud().status_text(), "Can't open broken:")
	# A readable file that breaks a rule of the map.
	var old := AdventureMapBuilder.doc_example(_rules)
	old.objects[4].def_id = &"old_mine"
	AdventureMapFile.write(MAPS_DIR.path_join("old.mwmap"), old)
	preview.open_map("old")
	assert_eq(preview.map, shown)
	assert_string_contains(_hud().status_text(), "unknown object 'old_mine'")


func test_controls_are_touch_sized() -> void:
	var controls := _hud().find_children("*", "Button", true, false) + _hud().find_children("*", "LineEdit", true, false)
	# Without the inner parts of the lists' own popup windows.
	controls = controls.filter(func(control: Control) -> bool: return control.get_viewport() == _hud().get_viewport())
	assert_eq(controls.size(), 11)
	for control: Control in controls:
		assert_gte(control.size.y, 52.0, control.name)


func test_seed_box_takes_any_64_bit_number() -> void:
	var hud := _hud()
	var random := hud.map_seed()
	_button("Random").pressed.emit()
	assert_ne(hud.map_seed(), random)
	hud.set_map_seed(5)
	_button("+").pressed.emit()
	assert_eq(hud.map_seed(), 6)
	_button("-").pressed.emit()
	assert_eq(hud.map_seed(), 5)
	for typed: Array in [["9223372036854775807", 9223372036854775807], ["-12", -12], ["99999999999999999999", -12],
			["cat", -12], ["", -12]]:
		hud.type_seed(typed[0])
		assert_eq(hud.map_seed(), typed[1], "typed '%s'" % typed[0])


func test_status_describes_the_map() -> void:
	var world: GeneratedWorld = WorldGenerator.new(_rules).generate(
			WorldGenRequest.create(WorldGenFixtures.shipped(&"border_duel", _rules), 1)).value
	var text := MapPreviewHud.describe(world.map, world.metrics)
	for part in ["Border Duel", "72×72", "seed 1", "3 regions", "%d territories" % world.map.territories.size(),
			"%d objects" % world.map.objects.size(), "%d guards" % world.map.guards.size(), "Fair", "nodes ", " KB"]:
		assert_string_contains(text, part)
	assert_string_contains(MapPreviewHud.describe(AdventureMapBuilder.doc_example(_rules), WorldMetrics.new()), "Not fair")
