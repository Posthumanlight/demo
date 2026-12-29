extends GutTest
## Turn 0 in the sandbox (docs/design/deployment.md): on a scenario with deploy zones each side rearranges its
## units, then presses Ready; round 1 starts after the last side.
##
##   0 1 2 3 4 5 6 7        zones: side 1 x 0..2, side 2 x 5..7
## 0 B B . . . . . .        B  unit 1, side 1, 2x2 at (0, 0)
## 1 B B . . . . E .        R  unit 2, side 1, 1x1 at (0, 3)
## 2 . . . . . . . .        E  unit 3, side 2, 1x1 at (6, 1)
## 3 R . . . . . . .

const SCENE := preload("res://client/battle/battle_sandbox.tscn")

var sandbox: BattleSandbox
var camera: Camera3D


func before_each() -> void:
	await _load(_zoned_scenario())


func _zoned_scenario() -> BattleScenarioDef:
	var west: Array = []
	var east: Array = []
	for y in 4:
		for x in 3:
			west.append(Vector2i(x, y))
			east.append(Vector2i(x + 5, y))
	return BattleBuilder.new().map(["........", "........", "........", "........"]) \
		.unit(1, Vector2i(0, 0), 2).with_stats({StatIds.SPEED: 5}) \
		.unit(1, Vector2i(0, 3)).with_stats({StatIds.SPEED: 4}) \
		.unit(2, Vector2i(6, 1)).with_stats({StatIds.SPEED: 9}) \
		.deploy_zone([1], west).deploy_zone([2], east).scenario()


func _load(scenario: BattleScenarioDef) -> void:
	sandbox = SCENE.instantiate()
	sandbox.scenario = scenario
	add_child_autofree(sandbox)
	await wait_process_frames(2)
	camera = sandbox.get_node("Camera3D")
	await _settle()


func _hud() -> SandboxHud:
	return sandbox.get_node("SandboxHud") as SandboxHud


func _deployment() -> DeploymentController:
	return sandbox.get_node_or_null("DeploymentController") as DeploymentController


func _live_children(type: Variant) -> int:
	var count := 0
	for child in sandbox.get_children():
		if is_instance_of(child, type) and not child.is_queued_for_deletion():
			count += 1
	return count


## Waits until no controller is playing events.
func _settle() -> void:
	for i in 600:
		var dc := _deployment()
		var sc := sandbox.get_node_or_null("SandboxController") as SandboxController
		var busy := (dc != null and not dc.is_queued_for_deletion() and dc.is_busy()) \
			or (sc != null and sc.is_busy())
		if not busy:
			await wait_process_frames(2)
			return
		await wait_process_frames(1)
	fail_test("events never finished playing")


func _tap(cell: Vector2i) -> void:
	var screen := camera.unproject_position(BoardCoords.cell_center(cell))
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = screen
		_deployment()._unhandled_input(e)
	await _settle()


func _press_ready() -> void:
	_hud().deployment_panel._ready_button.pressed.emit()
	await wait_process_frames(2)
	await _settle()


func test_hand_made_map_has_no_turn_0() -> void:
	await _load(preload("res://data/scenarios/demo_sandbox.tres"))
	assert_null(_deployment())
	assert_eq(sandbox.state.turns.round_number, 1)
	assert_false(_hud().deployment_panel.visible)


func test_zoned_scenario_opens_turn_0_for_side_1() -> void:
	assert_not_null(_deployment())
	assert_eq(_live_children(SandboxController), 0, "no battle controller during turn 0")
	assert_false(sandbox.state.turns.has_started())
	assert_eq(sandbox.state.deployment.current_side(), 1)
	assert_true(_hud().deployment_panel.visible)
	assert_string_contains(_hud().deployment_panel._side_label.text, "Side 1")
	assert_gte(_hud().deployment_panel._ready_button.custom_minimum_size.y, float(SandboxHud.BUTTON_HEIGHT))


func test_tap_own_unit_then_legal_cell_redeploys() -> void:
	await _tap(Vector2i(0, 3))
	assert_eq(_deployment().selected_unit_id(), 2)
	await _tap(Vector2i(2, 2))
	assert_eq(sandbox.state.unit(2).anchor, Vector2i(2, 2))
	var view := (sandbox.get_node("UnitsView") as UnitsView).view(2)
	assert_almost_eq(view.position, BoardCoords.footprint_center(Vector2i(2, 2), 1), Vector3.ONE * 0.01,
		"the figure hopped to its new cell")


func test_tap_2x2_at_zone_edge_stays_inside() -> void:
	await _tap(Vector2i(1, 1))
	assert_eq(_deployment().selected_unit_id(), 1)
	await _tap(Vector2i(2, 2))
	var unit := sandbox.state.unit(1)
	assert_eq(unit.anchor, Vector2i(1, 1), "the covering anchor nearest the unit")
	assert_true(sandbox.state.deployment.zone_for(1).contains_footprint(unit.anchor, 2))


func test_tap_outside_the_zone_moves_nothing() -> void:
	await _tap(Vector2i(0, 3))
	await _tap(Vector2i(4, 3))
	assert_eq(sandbox.state.unit(2).anchor, Vector2i(0, 3))


func test_tap_outside_the_zone_shows_the_reason_at_the_tap() -> void:
	await _tap(Vector2i(0, 3))
	watch_signals(_deployment())
	await _tap(Vector2i(4, 3))
	var params: Array = get_signal_parameters(_deployment(), "order_rejected")
	assert_eq(params[1], camera.unproject_position(BoardCoords.cell_center(Vector2i(4, 3))), "at the tap")
	var tip := _hud()._tooltip
	assert_true(tip.visible, "shown in the tooltip, even with debug hidden")
	assert_eq(tip.text(), "Can't deploy there")
	assert_eq(_hud()._status.text, params[0], "the full message stays in the debug status")


func test_ready_wait_message_is_debug_only() -> void:
	_hud().deployment_panel._ready_button.pressed.emit()
	_hud().deployment_panel._ready_button.pressed.emit()
	assert_eq(_hud()._status.text, DeploymentController.WAIT_MESSAGE)
	assert_false(_hud()._tooltip.visible, "no pointer: no tooltip")
	await _settle()


func test_the_enemy_can_be_inspected_but_not_moved() -> void:
	await _tap(Vector2i(6, 1))
	assert_eq(_deployment().selected_unit_id(), 3, "selected (for Remove), not movable")
	await _tap(Vector2i(5, 1))
	assert_eq(sandbox.state.unit(3).anchor, Vector2i(6, 1))


func test_selected_unit_is_a_footprint() -> void:
	await _tap(Vector2i(1, 1))
	assert_eq(_deployment().selected_unit_id(), 1)
	var highlights := sandbox.get_node("HighlightView") as HighlightView
	var expected: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	assert_eq(highlights.cells_in(HighlightView.LAYER_SELECTION), expected)
	for cell in expected:
		assert_eq(highlights.key_at(cell), HighlightGrid.footprint_key(Vector2i(0, 0)), "one 2x2 outline %s" % cell)


func test_ready_hands_turn_0_to_side_2() -> void:
	await _press_ready()
	assert_eq(sandbox.state.deployment.current_side(), 2)
	assert_string_contains(_hud().deployment_panel._side_label.text, "Side 2")
	await _tap(Vector2i(6, 1))
	await _tap(Vector2i(7, 3))
	assert_eq(sandbox.state.unit(3).anchor, Vector2i(7, 3))


func test_ready_twice_starts_round_1_and_hands_over() -> void:
	await _press_ready()
	await _press_ready()
	assert_eq(sandbox.state.turns.round_number, 1)
	assert_eq(_live_children(SandboxController), 1)
	assert_eq(_live_children(DeploymentController), 0)
	assert_false(_hud().deployment_panel.visible)
	assert_eq(sandbox.state.turns.active_id(), 3, "the fastest unit acts first")


func test_ready_pressed_twice_while_busy_counts_once() -> void:
	_hud().deployment_panel._ready_button.pressed.emit()
	_hud().deployment_panel._ready_button.pressed.emit()
	assert_eq(_hud()._status.text, DeploymentController.WAIT_MESSAGE, "the ignored press says why")
	await _settle()
	assert_eq(sandbox.state.deployment.current_side(), 2)
	assert_false(sandbox.state.turns.has_started())


func test_generate_during_turn_0_restarts_cleanly() -> void:
	var old := _deployment()
	var hud := _hud()
	hud.select_preset(&"open")
	hud.set_map_seed(3)
	hud._generate_button.pressed.emit()
	await wait_process_frames(3)
	await _settle()
	assert_false(is_instance_valid(old) and not old.is_queued_for_deletion(), "the old controller is gone")
	assert_eq(_live_children(DeploymentController), 1)
	assert_eq(_live_children(SandboxController), 0)
	assert_eq(sandbox.state.deployment.current_side(), 1)
	assert_true(hud.deployment_panel.visible)


# --- Demo: add and remove units (SandboxArmyEditor) ---------------------------------------------------------


func _panel() -> DeploymentPanel:
	return _hud().deployment_panel


## Presses a demo button and waits for the rebuilt battle to reopen turn 0.
func _press(button: Button) -> void:
	button.pressed.emit()
	await wait_process_frames(3)
	await _settle()


func test_demo_pickers_list_unit_types_and_deploying_sides() -> void:
	var panel := _panel()
	assert_true(panel._unit_ids.has(&"magi_noviate"), str(panel._unit_ids))
	assert_eq(panel._sides, PackedInt32Array([1, 2]))
	for button: Button in [panel._type_prev, panel._type_next, panel._side_prev, panel._side_next, panel._add_button,
			panel._remove_button]:
		assert_gte(button.custom_minimum_size.y, float(HudColumn.TOUCH_HEIGHT))
	panel._side_next.pressed.emit()
	assert_eq(panel.selected_side(), 2)
	panel._side_next.pressed.emit()
	assert_eq(panel.selected_side(), 1, "wraps around")


func test_add_button_adds_unit_in_turn_0() -> void:
	await _tap(Vector2i(0, 3))
	await _tap(Vector2i(2, 3))
	var panel := _panel()
	panel.select_unit_id(&"magi_noviate")
	await _press(panel._add_button)
	assert_eq(sandbox.state.sorted_units().size(), 4)
	var added := sandbox.state.unit(4)
	assert_eq(added.type.id, &"magi_noviate")
	assert_eq(added.side, 1)
	assert_true(sandbox.state.deployment.zone_for(1).contains_footprint(added.anchor, added.size()))
	assert_eq(sandbox.state.unit(2).anchor, Vector2i(2, 3), "turn-0 moves are kept")
	assert_false(sandbox.state.turns.has_started())
	assert_eq(sandbox.state.deployment.current_side(), 1)
	assert_eq(_live_children(DeploymentController), 1)
	assert_true((sandbox.get_node("UnitsView") as UnitsView).has_unit(4))


func test_remove_selected_unit() -> void:
	await _tap(Vector2i(0, 3))
	await _press(_panel()._remove_button)
	assert_eq(sandbox.state.sorted_units().size(), 2)
	assert_eq(sandbox.state.deployment.current_side(), 1)


func test_remove_with_nothing_selected_shows_message() -> void:
	await _press(_panel()._remove_button)
	assert_eq(sandbox.state.sorted_units().size(), 3)
	assert_eq(_hud()._status.text, "Select a unit to remove.")


func test_remove_last_unit_of_a_side_refused() -> void:
	await _tap(Vector2i(6, 1))
	var before := sandbox.state
	await _press(_panel()._remove_button)
	assert_eq(sandbox.state, before, "the battle was not rebuilt")
	assert_eq(_hud()._status.text, "A side needs at least one unit.")


func test_overlay_toggles_set_during_turn_0_reach_the_battle_controller() -> void:
	_hud()._zones_toggle.button_pressed = true
	_hud()._zoc_toggle.button_pressed = true
	await _press_ready()
	await _press_ready()
	var controller := sandbox.get_node("SandboxController") as SandboxController
	assert_true(controller.show_deploy, "the Zones checkbox is on, so the zones show")
	assert_true(controller.show_zoc, "the ZoC checkbox is on, so the ZoC shows")
