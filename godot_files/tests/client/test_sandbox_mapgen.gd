extends GutTest
## Generating a battle on a random map from the sandbox HUD (docs/design/procedural-battle-maps.md, task 12).

const SCENE := preload("res://client/battle/battle_sandbox.tscn")

var sandbox: BattleSandbox
var controller: SandboxController


func before_each() -> void:
	sandbox = SCENE.instantiate()
	add_child_autofree(sandbox)
	await wait_process_frames(2)
	_refresh_controller()


func _refresh_controller() -> void:
	controller = sandbox.get_node("SandboxController")


func _hud() -> SandboxHud:
	return sandbox.get_node("SandboxHud") as SandboxHud


## Presses the HUD's Generate button for a preset, seed and size, then lets the restarted battle open (turn 0
## confirmed as deployed).
func _generate(preset: StringName, seed_value: int, size_class: int = MapSizeClass.AUTO) -> void:
	var hud := _hud()
	hud.select_preset(preset)
	hud.set_map_seed(seed_value)
	hud.select_size(size_class)
	hud._generate_button.pressed.emit()
	await wait_process_frames(3)
	await _finish_deployment()
	_refresh_controller()
	for i in 600:
		if controller._mode != SandboxController.Mode.ANIMATING:
			return
		await wait_process_frames(1)
	fail_test("the restarted battle never opened")


## Generated maps open with turn 0 (docs/design/deployment.md): presses Ready for every side as deployed, until
## the battle controller takes over.
func _finish_deployment() -> void:
	for i in 1200:
		var deployment := sandbox.get_node_or_null("DeploymentController") as DeploymentController
		if deployment == null or deployment.is_queued_for_deletion():
			if sandbox.state.turns.has_started():
				await wait_process_frames(2)
				return
		elif not deployment.is_busy():
			_hud().deployment_panel._ready_button.pressed.emit()
		await wait_process_frames(1)
	fail_test("turn 0 never finished")


func _board_tile_count() -> int:
	var board := sandbox.get_node("BoardView")
	var total := 0
	for child in board.get_children():
		var layer := child as MultiMeshInstance3D
		if layer != null and not layer.is_queued_for_deletion():
			total += layer.multimesh.instance_count
	return total


func _terrain_grid(state: BattleState) -> Array[StringName]:
	var out: Array[StringName] = []
	for y in state.grid.height:
		for x in state.grid.width:
			out.append(state.grid.terrain_at(Vector2i(x, y)).id)
	return out


func test_the_demo_still_starts_on_its_hand_made_map() -> void:
	assert_eq(sandbox.state.grid.width, 16)
	assert_eq(sandbox.state.grid.height, 12)
	assert_eq(_board_tile_count(), 16 * 12)
	assert_eq(sandbox.state.turns.active_id(), 4)


func test_generate_restarts_on_a_board_of_the_generated_size() -> void:
	await _generate(&"chokepoints", 5)
	var grid := sandbox.state.grid
	assert_gte(grid.width, 17)
	assert_gte(grid.height, 13)
	assert_eq(_board_tile_count(), grid.width * grid.height)
	assert_true(sandbox.state.turns.has_started())


func test_every_placement_has_a_unit_view() -> void:
	await _generate(&"chokepoints", 5)
	var units := sandbox.get_node("UnitsView") as UnitsView
	var seen := 0
	for unit in sandbox.state.sorted_units():
		assert_true(units.has_unit(unit.id), "unit %d" % unit.id)
		seen += 1
	assert_eq(seen, sandbox.current_scenario.placements.size())
	assert_false(units.has_unit(999))


func test_the_provenance_line_names_the_preset_size_and_seed() -> void:
	await _generate(&"chokepoints", 5)
	var text := _hud()._provenance.text
	assert_true(text.begins_with("chokepoints · 17×13 · seed 5 · v"), text)


func test_provenance_text_marks_a_fallback() -> void:
	assert_eq(SandboxHud.describe_map(&"open", 7, 1, true, Vector2i(21, 15)), "open · 21×15 · seed 7 · v1 (fallback)")
	assert_eq(SandboxHud.describe_map(&"open", 7, 1, false, Vector2i(17, 13)), "open · 17×13 · seed 7 · v1")


func test_the_map_panel_buttons_are_touch_sized() -> void:
	var hud := _hud()
	for button: Button in [hud._preset_button, hud._size_button, hud._zones_toggle, hud._seed_minus, hud._seed_plus,
			hud._generate_button]:
		assert_gte(button.custom_minimum_size.y, 52.0)


func test_the_size_button_cycles_auto_small_medium_large() -> void:
	var hud := _hud()
	assert_eq(hud.size_class(), MapSizeClass.AUTO, "Auto by default")
	assert_eq(hud._size_button.text, "Size: Auto")
	var seen: Array[int] = []
	for i in 4:
		hud._size_button.pressed.emit()
		seen.append(hud.size_class())
	assert_eq(seen, [MapSizeClass.SMALL, MapSizeClass.MEDIUM, MapSizeClass.LARGE, MapSizeClass.AUTO] as Array[int])
	hud.select_size(MapSizeClass.MEDIUM)
	assert_eq(hud._size_button.text, "Size: Medium 21×15")


func test_generate_with_a_forced_size_builds_that_size() -> void:
	await _generate(&"flanks", 3, MapSizeClass.LARGE)
	var grid := sandbox.state.grid
	assert_eq(Vector2i(grid.width, grid.height), MapSizeClass.size_of(MapSizeClass.LARGE))
	assert_eq(_board_tile_count(), grid.width * grid.height)
	var units := sandbox.get_node("UnitsView") as UnitsView
	for unit in sandbox.state.sorted_units():
		assert_true(units.has_unit(unit.id), "unit %d" % unit.id)
	assert_true(_hud()._provenance.text.contains("25×17"), _hud()._provenance.text)


func test_auto_size_still_picks_small_for_the_demo_armies() -> void:
	await _generate(&"open", 2, MapSizeClass.AUTO)
	var grid := sandbox.state.grid
	assert_eq(Vector2i(grid.width, grid.height), MapSizeClass.size_of(MapSizeClass.SMALL))


func test_presets_are_listed_sorted_by_file_name() -> void:
	var ids := _hud().preset_ids()
	assert_eq(ids, [&"chokepoints", &"flanks", &"open"] as Array[StringName])


func test_the_zones_toggle_shows_the_deploy_layer() -> void:
	await _generate(&"chokepoints", 5)
	var highlights := sandbox.get_node("HighlightView") as HighlightView
	var layer := highlights._layers[HighlightView.LAYER_DEPLOY] as MultiMeshInstance3D
	assert_eq(layer.multimesh.instance_count, 0, "hidden by default")
	var expected := 0
	for zone in sandbox.current_scenario.deploy_zones:
		expected += zone.cells.size()
	assert_gt(expected, 0)
	_hud()._zones_toggle.button_pressed = true
	assert_eq(layer.multimesh.instance_count, expected)
	controller._confirm([EndTurnOrder.new(sandbox.state.turns.active_id())])
	for i in 600:
		if controller._mode != SandboxController.Mode.ANIMATING:
			break
		await wait_process_frames(1)
	assert_eq(layer.multimesh.instance_count, expected, "survives the turn's highlight refresh")
	_hud()._zones_toggle.button_pressed = false
	assert_eq(layer.multimesh.instance_count, 0)
	await wait_process_frames(2)  # lets the HUD's replaced ability buttons finish freeing


func test_restarting_hides_the_zones() -> void:
	await _generate(&"open", 3)
	_hud()._zones_toggle.button_pressed = true
	await _generate(&"open", 4)
	var highlights := sandbox.get_node("HighlightView") as HighlightView
	assert_eq((highlights._layers[HighlightView.LAYER_DEPLOY] as MultiMeshInstance3D).multimesh.instance_count, 0)
	assert_false(_hud()._zones_toggle.button_pressed)


func test_the_same_preset_and_seed_give_the_same_board() -> void:
	await _generate(&"flanks", 11)
	var first := _terrain_grid(sandbox.state)
	var first_anchors: Array[Vector2i] = []
	for unit in sandbox.state.sorted_units():
		first_anchors.append(unit.anchor)
	await _generate(&"chokepoints", 2)
	await _generate(&"flanks", 11)
	assert_eq(_terrain_grid(sandbox.state), first)
	var second_anchors: Array[Vector2i] = []
	for unit in sandbox.state.sorted_units():
		second_anchors.append(unit.anchor)
	assert_eq(second_anchors, first_anchors)


func test_the_seed_never_goes_below_zero() -> void:
	_hud().set_map_seed(0)
	_hud()._seed_minus.pressed.emit()
	assert_eq(_hud()._map_seed, 0)


func _mouse_button(at: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	return event


func test_a_tap_below_the_left_panel_reaches_the_board() -> void:
	await wait_process_frames(2)
	var scroll := _hud()._left_scroll
	var content_bottom := (scroll.get_child(0) as Control).get_global_rect().end.y
	var visible := get_viewport().get_visible_rect()
	assert_lt(content_bottom + 40.0, visible.end.y, "the default viewport has room below the panel")
	assert_almost_eq(scroll.get_global_rect().end.y, content_bottom, 1.0, "the scroll area ends at its content")
	var at := Vector2(scroll.get_global_rect().position.x + 40.0, content_bottom + 20.0)
	controller._taps.cancel()
	# Local (canvas) coordinates: the headless window is stretched, so window pixels differ from canvas units.
	get_viewport().push_input(_mouse_button(at, true), true)
	assert_true(controller._taps._pressing, "the press below the panel reached the controller's _unhandled_input")
	assert_eq(controller._taps._press_position, at)
	get_viewport().push_input(_mouse_button(at, false), true)
	await wait_process_frames(2)


func test_generate_is_reachable_on_a_short_viewport() -> void:
	var original_size := get_window().size
	get_window().size = Vector2i(640, 360)
	await wait_process_frames(2)
	var hud := _hud()
	var scroll := hud._left_scroll
	var visible := get_viewport().get_visible_rect()
	assert_true(visible.encloses(scroll.get_global_rect()), "the left column fits the viewport")
	scroll.ensure_control_visible(hud._generate_button)
	await wait_process_frames(2)
	var inside := scroll.get_global_rect().grow(1.0).encloses(hud._generate_button.get_global_rect())
	assert_true(inside, "Generate is inside the scrolled area: %s in %s" % [
		hud._generate_button.get_global_rect(), scroll.get_global_rect()])
	assert_gte(hud._generate_button.size.y, 52.0)
	get_window().size = original_size
	await wait_process_frames(2)


func test_a_left_panel_taller_than_the_viewport_scrolls_within_it() -> void:
	var scroll := _hud()._left_scroll
	var content := scroll.get_child(0) as Control
	content.custom_minimum_size = Vector2(0, 3000)
	await wait_process_frames(2)
	var visible := get_viewport().get_visible_rect()
	assert_almost_eq(scroll.get_global_rect().end.y, visible.end.y - 12.0, 1.0, "the column stops 12 px above the bottom")
	assert_gt(scroll.get_v_scroll_bar().max_value, scroll.size.y, "the content scrolls")
	content.custom_minimum_size = Vector2.ZERO
	await wait_process_frames(2)
	assert_almost_eq(scroll.get_global_rect().end.y, content.get_global_rect().end.y, 1.0, "shrinks back to the content")


func test_a_restart_leaves_one_controller() -> void:
	await _generate(&"open", 1)
	var old_controller := controller
	await _generate(&"open", 2)
	await wait_process_frames(2)
	assert_false(is_instance_valid(old_controller), "the old controller is freed")
	var count := 0
	for child in sandbox.get_children():
		if child is SandboxController and not child.is_queued_for_deletion():
			count += 1
	assert_eq(count, 1)
	var before := sandbox.state.turns.active_id()
	_hud()._end_turn.pressed.emit()
	await wait_process_frames(3)
	assert_ne(sandbox.state.turns.active_id(), before, "End turn reaches the new controller")
