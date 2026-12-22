extends GutTest
## The sandbox HUD's debug toggle (docs/design/combat-ui.md §3): hiding it hides every marked widget and
## nothing else, switches ZoC and Zones off, shrinks the columns, and survives a battle rebuild.

const SCENE := preload("res://client/battle/battle_sandbox.tscn")

var sandbox: BattleSandbox
var hud: SandboxHud


func before_each() -> void:
	sandbox = SCENE.instantiate()
	sandbox.scenario = _scenario()
	add_child_autofree(sandbox)
	await wait_process_frames(3)
	hud = sandbox.get_node("SandboxHud") as SandboxHud
	await _settle()


func _scenario() -> BattleScenarioDef:
	var west: Array = []
	var east: Array = []
	for y in 4:
		for x in 3:
			west.append(Vector2i(x, y))
			east.append(Vector2i(x + 5, y))
	return BattleBuilder.new().map(["........", "........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 5}) \
		.unit(2, Vector2i(6, 1)).with_stats({StatIds.SPEED: 9}) \
		.deploy_zone([1], west).deploy_zone([2], east).scenario()


func _settle() -> void:
	for i in 600:
		if not sandbox.is_busy():
			await wait_process_frames(2)
			return
		await wait_process_frames(1)


func _controller() -> SandboxController:
	return sandbox.get_node_or_null("SandboxController") as SandboxController


func _toggle() -> DebugToggle:
	return _find(hud, DebugToggle) as DebugToggle


func _find(node: Node, type: Variant) -> Node:
	if is_instance_of(node, type):
		return node
	for child in node.get_children():
		var found := _find(child, type)
		if found != null:
			return found
	return null


## Every Control under `node`, parents first.
func _controls(node: Node, out: Array) -> Array:
	for child in node.get_children():
		if child is Control:
			out.append(child)
		_controls(child, out)
	return out


func _finish_deployment() -> void:
	for i in 4:
		if sandbox.get_node_or_null("DeploymentController") == null:
			break
		hud.deployment_panel.ready_pressed.emit()
		await wait_process_frames(2)
		await _settle()


func test_debug_shown_by_default() -> void:
	assert_true(_toggle().is_debug_shown())
	assert_true(hud.debug_shown())
	var marked := get_tree().get_nodes_in_group(DebugUi.GROUP)
	assert_gt(marked.size(), 0)
	for node: Control in marked:
		assert_true(node.visible, "%s is shown by default" % node.name)


func test_toggle_is_in_the_left_column_and_not_debug() -> void:
	var toggle := _toggle()
	assert_not_null(toggle)
	assert_false(toggle.is_in_group(DebugUi.GROUP))
	assert_true(hud._left_scroll.is_ancestor_of(toggle))


func test_hiding_hides_every_marked_widget_and_nothing_else() -> void:
	await _finish_deployment()
	_toggle().button_pressed = false
	for node: Control in get_tree().get_nodes_in_group(DebugUi.GROUP):
		assert_false(node.visible, "%s is hidden" % node.name)
	for control: Control in _controls(hud, []):
		if control.is_in_group(DebugUi.GROUP):
			continue
		if control == hud._vp_button or control == hud._vp_breakdown or control == hud._toast \
				or control == hud._missions_box or control == hud._result or control == hud.deployment_panel \
				or control == hud._tooltip or hud._tooltip.is_ancestor_of(control):
			continue  # shown by their own state (no VP play, no result, turn 0 over, no tip showing)
		assert_true(control.visible or _hidden_by_parent(control, hud), "%s stays visible" % control.name)
	assert_true(hud._info.is_visible_in_tree())
	assert_true(hud._end_turn.is_visible_in_tree())
	assert_true(hud._round.is_visible_in_tree())
	assert_true(_toggle().is_visible_in_tree())
	assert_false(hud._status.is_visible_in_tree())
	assert_false(hud._seed.is_visible_in_tree())
	assert_false(hud._zoc_toggle.is_visible_in_tree())
	assert_false(hud._zones_toggle.is_visible_in_tree())
	assert_false(hud._generate_button.is_visible_in_tree())
	assert_false(hud._provenance.is_visible_in_tree())


func _hidden_by_parent(control: Control, root: Node) -> bool:
	var parent := control.get_parent()
	while parent != null and parent != root:
		if parent is Control and not (parent as Control).visible:
			return true
		parent = parent.get_parent()
	return false


func test_deployment_real_widgets_stay_and_demo_box_hides() -> void:
	assert_true(hud.deployment_panel.visible)
	_toggle().button_pressed = false
	assert_true(hud.deployment_panel.visible)
	assert_true(hud.deployment_panel._ready_button.is_visible_in_tree())
	assert_true(hud.deployment_panel._side_label.is_visible_in_tree())
	assert_false(hud.deployment_panel._add_button.is_visible_in_tree())
	assert_false(hud.deployment_panel._remove_button.is_visible_in_tree())


func test_the_hud_marks_the_deployment_panels_debug_widgets() -> void:
	var widgets := hud.deployment_panel.debug_widgets()
	assert_eq(widgets.size(), 2, "the hint and the demo box")
	for widget in widgets:
		assert_true(widget.is_in_group(DebugUi.GROUP), widget.name)
	var bare := DeploymentPanel.new()
	for widget in bare.debug_widgets():
		assert_false(widget.is_in_group(DebugUi.GROUP), "the panel does not mark itself")
	bare.free()


func test_f3_toggles() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F3
	event.pressed = true
	_toggle()._unhandled_input(event)
	assert_false(hud.debug_shown())
	assert_false(hud._status.is_visible_in_tree())
	_toggle()._unhandled_input(event)
	assert_true(hud.debug_shown())
	assert_true(hud._status.is_visible_in_tree())


func test_hiding_turns_zoc_and_zones_off_and_showing_does_not_turn_them_back_on() -> void:
	await _finish_deployment()
	hud._zoc_toggle.button_pressed = true
	hud._zones_toggle.button_pressed = true
	var controller := _controller()
	assert_true(controller.show_zoc)
	assert_true(controller.show_deploy)
	_toggle().button_pressed = false
	assert_false(hud.zoc_shown())
	assert_false(hud.zones_shown())
	assert_false(controller.show_zoc)
	assert_false(controller.show_deploy)
	assert_eq(sandbox._highlights.cells_in(HighlightView.LAYER_ZOC).size(), 0)
	_toggle().button_pressed = true
	assert_false(hud.zoc_shown())
	assert_false(hud.zones_shown())
	assert_false(controller.show_zoc)
	assert_false(controller.show_deploy)


func test_hidden_debug_survives_a_rebuild() -> void:
	_toggle().button_pressed = false
	sandbox.start_battle(_scenario(), 7)
	await wait_process_frames(2)
	await _settle()
	assert_false(hud.debug_shown())
	for node: Control in get_tree().get_nodes_in_group(DebugUi.GROUP):
		assert_false(node.visible, "%s stays hidden after a rebuild" % node.name)
	assert_false(hud._status.is_visible_in_tree())
	assert_false(hud.deployment_panel._add_button.is_visible_in_tree())


func test_widgets_marked_later_respect_the_hidden_state() -> void:
	_toggle().button_pressed = false
	var late := Label.new()
	hud.mark_debug(late)
	hud._left_scroll.get_child(0).get_child(0).add_child(late)
	assert_false(late.visible)
	_toggle().button_pressed = true
	assert_true(late.visible)


func test_columns_shrink_when_debug_is_hidden() -> void:
	var before := hud._left_scroll.offset_bottom
	_toggle().button_pressed = false
	assert_lt(hud._left_scroll.offset_bottom, before)
	_toggle().button_pressed = true
	assert_almost_eq(hud._left_scroll.offset_bottom, before, 1.0)


func test_both_columns_have_the_dark_panel_style() -> void:
	for scroll: ScrollContainer in [hud._left_scroll, hud._right_scroll]:
		var style := (scroll.get_child(0) as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(style)
		assert_gte(style.bg_color.a, 0.85)


func test_world_map_button_is_a_debug_widget_that_leads_to_the_preview() -> void:
	var button: Button = hud.find_children("*", "Button", true, false).filter(
			func(found: Button) -> bool: return found.text == "World map")[0]
	assert_true(button.is_visible_in_tree())
	hud.set_debug_shown(false)
	assert_false(button.is_visible_in_tree())
	assert_true(ResourceLoader.exists(BattleSandbox.MAP_PREVIEW_SCENE))
	var opened: Array[String] = []
	sandbox.change_scene = func(path: String) -> void: opened.append(path)
	button.pressed.emit()
	assert_eq(opened, [BattleSandbox.MAP_PREVIEW_SCENE] as Array[String])


## The animations need the scene until they end.
func test_the_world_map_waits_for_the_animations() -> void:
	var opened: Array[String] = []
	sandbox.change_scene = func(path: String) -> void: opened.append(path)
	hud.deployment_panel.ready_pressed.emit()
	assert_true(sandbox.is_busy())
	hud.world_map_requested.emit()
	assert_eq(opened, [] as Array[String])
	assert_string_contains(hud._status.text, "Wait for the animations to finish")
	await _settle()
	hud.world_map_requested.emit()
	assert_eq(opened, [BattleSandbox.MAP_PREVIEW_SCENE] as Array[String])
