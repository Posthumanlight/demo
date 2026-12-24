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


## Land of one territory with a control node; 72 tiles are as small as shipped maps get.
func _show_plain_map(side: int) -> void:
	var rows: Array[String] = []
	var land: Array[String] = []
	for y in side:
		rows.append(".".repeat(side))
		land.append("A".repeat(side))
	preview.show_map(AdventureMapBuilder.new(_rules).features(rows).territories(land).region(&"home", "A", 1) \
			.object(&"control_node", Vector2i(3, 3)).build())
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
	assert_eq((preview.get_node("World/Objects") as MapObjectView).count(&"city"), 3)
	assert_eq((preview.get_node("World/Overlay") as MapOverlayView).cells_image().get_size(), preview.map.size)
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
	other.free()
	await wait_process_frames(3)
	assert_null(preview.map, "nothing arrives anywhere")


## The proof that leaving also stops the work: the step after the one running never starts.
func test_leaving_cancels_the_running_request() -> void:
	var request := WorldGenRequest.create(WorldGenFixtures.shipped(&"border_duel", _rules), 1)
	var after := SpyStep.new()
	var generator := WorldGenerator.new(_rules)
	generator.set_steps([WaitForCancelStep.new(request), after] as Array[WorldGenStep])
	var job := WorldGenJob.new()
	add_child(job)
	assert_true(job.start(generator, request))
	remove_child(job)
	job.free()
	assert_true(request.is_cancelled)
	assert_eq(after.runs, 0)


## Keeps working until the request is cancelled, at most two seconds.
class WaitForCancelStep:
	extends WorldGenStep
	var _request: WorldGenRequest

	func _init(request: WorldGenRequest) -> void:
		_request = request

	func run(_ctx: WorldGenContext) -> void:
		for i in 200:
			if _request.is_cancelled:
				return
			OS.delay_msec(10)


class SpyStep:
	extends WorldGenStep
	var runs := 0

	func run(_ctx: WorldGenContext) -> void:
		runs += 1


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


func test_button_glides_to_the_strategic_view_and_back() -> void:
	await _show_plain_map(72)
	var rig := preview.get_node("CameraRig") as CameraRig
	var world := preview.get_node("World") as WorldMapView
	assert_true(world.is_strategic(), "a new map is seen as a whole")
	_button("Close view").pressed.emit()
	assert_true(world.is_strategic(), "nothing jumps")
	rig.snap()
	await wait_process_frames(2)
	assert_almost_eq(rig.current_distance(), MapPreview.CLOSE_DISTANCE, 0.01)
	assert_false(world.is_strategic())
	rig.pan_view(Vector2(20, 20))
	_button("Strategic view").pressed.emit()
	rig.snap()
	await wait_process_frames(2)
	assert_eq(rig.current_distance(), rig.max_distance())
	assert_true(world.is_strategic())
	assert_false(_button("Close view").disabled)
	var framed := rig.target.focus
	preview.frame_map()
	assert_eq(framed, rig.target.focus, "the whole map again")


func test_small_maps_stay_in_3d() -> void:
	assert_true(_button("Strategic view").disabled, "no map yet")
	await _show_plain_map(8)
	assert_false((preview.get_node("World") as WorldMapView).is_strategic())
	assert_true(_button("Strategic view").disabled)
	await _show_plain_map(72)
	assert_false(_button("Close view").disabled)


func test_grid_button_toggles_the_grid() -> void:
	await _show_doc_example()
	var world := preview.get_node("World") as WorldMapView
	assert_true(world.show_grid)
	_button("Grid: on").pressed.emit()
	assert_false(world.show_grid)
	_button("Grid: off").pressed.emit()
	assert_true(world.show_grid)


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
	var keep := _camera().unproject_position(Vector3(17.5, 3.3, 9.9))
	_press(keep, keep)
	assert_string_starts_with(_hud().info_text(), "City\n", "the keep, not the land behind it")
	var outside := _camera().unproject_position(Vector3(-5, 0, 5))
	_press(outside, outside)
	assert_eq(_hud().info_text(), "", "off the map")


func test_play_opens_the_match() -> void:
	var opened: Array[Node] = []
	preview.change_scene = func(scene: Node) -> void: opened.append(scene)
	await _show_doc_example()
	_button("Play").pressed.emit()
	assert_eq(opened.size(), 1)
	assert_is(opened[0], MatchScreen)
	add_child_autofree(opened[0])
	await wait_process_frames(2)
	assert_eq((opened[0] as MatchScreen).map, preview.map)


func test_play_needs_a_start() -> void:
	assert_true(_button("Play").disabled, "no map yet")
	await _show_doc_example()
	assert_false(_button("Play").disabled)
	var nowhere := AdventureMapBuilder.doc_example(_rules)
	nowhere.regions[0].start_slot = 0
	preview.show_map(nowhere)
	assert_true(_button("Play").disabled)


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


func test_saving_keeps_another_map_with_the_same_name() -> void:
	await _show_doc_example()
	preview.map.template_id = &"doc"
	preview.save_map()
	preview.save_map()
	assert_eq(_hud().saved_names(), PackedStringArray(["doc_0"]), "the same map again: the same file")
	var first := AdventureMapCodec.content_hash(preview.map)
	preview.show_map(AdventureMapBuilder.crossing_example(_rules))
	preview.map.template_id = &"doc"
	preview.save_map()
	assert_eq(_hud().saved_names(), PackedStringArray(["doc_0", "doc_0_2"]))
	assert_string_contains(_hud().status_text(), "Saved doc_0_2")
	preview.open_map("doc_0")
	assert_eq(AdventureMapCodec.content_hash(preview.map), first)


## A crafted file can hold thousands of mistakes; one label can't.
func test_a_long_list_of_errors_is_cut_short() -> void:
	var broken := AdventureMapBuilder.doc_example(_rules)
	for i in 50:
		var item := AdventureObject.new()
		item.id = 100 + i
		item.def_id = &"old_mine"
		broken.objects.append(item)
	AdventureMapFile.write(MAPS_DIR.path_join("broken.mwmap"), broken)
	preview.open_map("broken")
	assert_string_contains(_hud().status_text(), "object 100: unknown object 'old_mine'")
	assert_string_ends_with(_hud().status_text(), "and %d more" % (50 - MapPreviewHud.MAX_ERRORS))
	assert_eq(_hud().status_text().split("\n").size(), MapPreviewHud.MAX_ERRORS + 1)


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
	assert_eq(controls.size(), 14)
	for control: Control in controls:
		assert_gte(control.size.y, 52.0, control.name)


func test_the_options_open_over_the_map() -> void:
	var fixture := OptionsFixture.new()
	fixture.install(get_tree())
	_button("Options").pressed.emit()
	var panels := preview.get_children().filter(func(child: Node) -> bool: return child is OptionsPanel)
	assert_eq(panels.size(), 1)
	for panel: Node in panels:
		panel.free()
	fixture.restore()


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


func _type_into_the_seed_box(text: String) -> LineEdit:
	var box: LineEdit = _hud().find_children("*", "LineEdit", true, false).filter(
			func(found: LineEdit) -> bool: return found.get_viewport() == _hud().get_viewport())[0]
	box.grab_focus()
	box.text = text
	assert_true(box.has_focus())
	return box


## A real click, through the viewport.
func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		preview.get_viewport().push_input(event, true)


## Otherwise the camera keys would type, and a phone's keyboard would stay over the map.
func test_the_seed_box_gives_the_keyboard_back() -> void:
	await _show_doc_example()
	var box := _type_into_the_seed_box("41")
	_click(box.get_global_rect().get_center())
	assert_true(box.has_focus(), "a tap into the box keeps it")
	_click(_button("+").get_global_rect().get_center())
	assert_false(box.has_focus(), "another control")
	assert_eq(_hud().map_seed(), 42, "the typed number counts")
	box = _type_into_the_seed_box("7")
	_click(preview.get_viewport().get_visible_rect().get_center())
	assert_false(box.has_focus(), "the map")
	assert_eq(_hud().map_seed(), 7)


func test_status_describes_the_map() -> void:
	var world: GeneratedWorld = WorldGenerator.new(_rules).generate(
			WorldGenRequest.create(WorldGenFixtures.shipped(&"border_duel", _rules), 1)).value
	var text := MapPreviewHud.describe(world.map, world.metrics)
	for part in ["Border Duel", "72×72", "seed 1", "3 regions", "%d territories" % world.map.territories.size(),
			"%d objects" % world.map.objects.size(), "%d guards" % world.map.guards.size(), "Fair", "nodes ", " KB"]:
		assert_string_contains(text, part)
	assert_string_contains(MapPreviewHud.describe(AdventureMapBuilder.doc_example(_rules), WorldMetrics.new()), "Not fair")
