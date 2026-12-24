extends GutTest
## The options on the battle screen (docs/ui/display-options.md): the button, the board behind the panel, and the battle
## HUD at every UI size.

const SCENE := preload("res://client/battle/battle_sandbox.tscn")

var sandbox: BattleSandbox
var hud: SandboxHud
var fixture: OptionsFixture


func before_each() -> void:
	fixture = OptionsFixture.new()
	fixture.install(get_tree())
	get_window().size = Vector2i(1280, 720)
	sandbox = SCENE.instantiate()
	add_child_autofree(sandbox)
	hud = sandbox.get_node("SandboxHud")
	await wait_process_frames(2)
	for i in 600:
		if not sandbox.is_busy():
			break
		await wait_process_frames(1)
	await wait_process_frames(2)


func after_each() -> void:
	fixture.restore()
	await wait_process_frames(1)


func _panel() -> OptionsPanel:
	for child in sandbox.get_children():
		if child is OptionsPanel:
			return child
	return null


func _controller() -> SandboxController:
	return sandbox.get_node("SandboxController") as SandboxController


func _mouse(button_index: MouseButton, at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button_index
	event.pressed = pressed
	event.position = at
	event.global_position = at
	get_viewport().push_input(event, true)


func _two_fingers(at: Vector2, pressed: bool) -> void:
	for finger in 2:
		var event := InputEventScreenTouch.new()
		event.index = finger
		event.pressed = pressed
		event.position = at + Vector2(60.0 * finger, 0.0)
		get_viewport().push_input(event, true)


func _click(at: Vector2) -> void:
	_mouse(MOUSE_BUTTON_LEFT, at, true)
	_mouse(MOUSE_BUTTON_LEFT, at, false)


func test_the_button_opens_the_panel_and_stays_without_debug() -> void:
	assert_null(_panel())
	hud.set_debug_shown(false)
	await wait_process_frames(2)
	var button := hud.options_button()
	assert_true(button.is_visible_in_tree())
	assert_gte(button.size.y, 52.0)
	_click(button.get_global_rect().get_center())
	await wait_process_frames(1)
	assert_not_null(_panel())


## The Debug toggle shares its row, so the column is no taller than before.
func test_the_button_shares_the_debug_row() -> void:
	var toggle := hud.find_children("*", "Button", true, false).filter(
			func(button: Button) -> bool: return button is DebugToggle)[0] as DebugToggle
	assert_eq(hud.options_button().get_global_rect().position.y, toggle.get_global_rect().position.y)
	assert_false(hud.options_button().is_in_group(DebugUi.GROUP))


func test_the_board_behind_the_panel_takes_no_input() -> void:
	hud.options_requested.emit()
	await wait_process_frames(2)
	var rig := sandbox.get_node("CameraRig") as CameraRig
	var zoom := rig.target.zoom
	var at := get_viewport().get_visible_rect().size * Vector2(0.5, 0.05)
	_mouse(MOUSE_BUTTON_WHEEL_UP, at, true)
	_mouse(MOUSE_BUTTON_LEFT, at, true)
	assert_eq(rig.target.zoom, zoom, "the wheel")
	assert_false(_controller()._taps._pressing, "a press")
	_mouse(MOUSE_BUTTON_LEFT, at, false)
	watch_signals(rig)
	_two_fingers(at, true)
	assert_signal_not_emitted(rig, "gesture_started", "two fingers")
	_two_fingers(at, false)
	_panel().free()
	await wait_process_frames(1)
	_mouse(MOUSE_BUTTON_LEFT, at, true)
	assert_true(_controller()._taps._pressing, "the same press reaches the board without the panel")
	_mouse(MOUSE_BUTTON_LEFT, at, false)
	_two_fingers(at, true)
	assert_signal_emitted(rig, "gesture_started", "and so do two fingers")
	_two_fingers(at, false)


func test_the_battle_hud_stays_side_by_side_at_every_ui_size() -> void:
	for window: Vector2i in [Vector2i(1280, 720), Vector2i(1560, 720)]:
		get_window().size = window
		for percent in UiScale.SIZES:
			fixture.options.set_ui_percent(percent)
			for expanded: bool in [false, true]:
				hud.turn_feed.set_expanded(expanded)
				await wait_process_frames(3)
				var where := "%d%% in %s, expanded %s" % [percent, window, expanded]
				var visible := get_viewport().get_visible_rect()
				var left := hud._left_scroll.get_global_rect()
				var right := hud._right_scroll.get_global_rect()
				var strip := hud.turn_feed.strip().get_global_rect()
				assert_gt(strip.position.x, left.end.x, "right of the left column at " + where)
				assert_lt(strip.end.x, right.position.x, "left of the right column at " + where)
				for rect: Rect2 in [left, right, strip]:
					assert_true(visible.encloses(rect), "on screen at " + where)


func test_every_control_can_be_scrolled_to_at_the_largest_ui_size() -> void:
	get_window().size = Vector2i(1280, 720)
	fixture.options.set_ui_percent(150)
	await wait_process_frames(3)
	for pair: Array in [[hud._left_scroll, hud._generate_button], [hud._right_scroll, hud._end_turn]]:
		var column: HudColumn = pair[0]
		var control: Control = pair[1]
		column.ensure_control_visible(control)
		await wait_process_frames(2)
		assert_true(column.get_global_rect().grow(1.0).encloses(control.get_global_rect()), control.text)


## Where a unit is seen is where it is tapped, whatever the UI size.
func test_a_tap_means_the_same_cell_at_every_ui_size() -> void:
	var camera := sandbox.get_node("Camera3D") as Camera3D
	for percent in UiScale.SIZES:
		fixture.options.set_ui_percent(percent)
		await wait_process_frames(2)
		for unit in sandbox.state.sorted_units():
			var at := camera.unproject_position(BoardCoords.cell_center(unit.anchor))
			assert_eq(CellPicker.pick(camera, at, sandbox.state.grid), unit.anchor, "%d%%" % percent)
