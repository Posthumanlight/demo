extends GutTest
## The camera rig inside the real sandbox: framing per battle, and pinches never becoming taps.

const SCENE := preload("res://client/battle/battle_sandbox.tscn")

var sandbox: BattleSandbox
var controller: SandboxController
var camera: Camera3D
var rig: CameraRig


func before_each() -> void:
	sandbox = SCENE.instantiate()
	add_child_autofree(sandbox)
	await wait_process_frames(2)
	_refresh()


func _refresh() -> void:
	controller = sandbox.get_node_or_null("SandboxController")  # null during turn 0 (generated maps)
	camera = sandbox.get_node("Camera3D")
	rig = sandbox.get_node("CameraRig") as CameraRig


func _screen(cell: Vector2i) -> Vector2:
	return camera.unproject_position(BoardCoords.cell_center(cell))


func _mouse(position: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = position
	controller._unhandled_input(e)


func _finger(index: int, position: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = position
	e.pressed = pressed
	rig._unhandled_input(e)


## A living unit that is not the active one: tapping it inspects it (selection_changed).
func _inactive_unit_cell() -> Vector2i:
	for unit in sandbox.state.sorted_units():
		if not sandbox.state.turns.is_active(unit.id):
			return unit.anchor
	fail_test("no inactive unit")
	return Vector2i.ZERO


func test_rig_drives_the_scene_camera() -> void:
	assert_not_null(rig)
	assert_eq(rig.camera, camera)


## Every event goes to both the rig and the battle controller (GUT's own output panel covers the viewport, so
## events are handed over directly, as in the other sandbox tests): the rig pans, the controller sees no tap.
func test_right_drag_pans_without_selecting() -> void:
	watch_signals(controller)
	var at := _screen(_inactive_unit_cell())
	var start := rig.target.focus
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT
	press.pressed = true
	press.position = at
	var motion := InputEventMouseMotion.new()
	motion.position = at + Vector2(60, 0)
	motion.button_mask = MOUSE_BUTTON_MASK_RIGHT
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	release.position = motion.position
	for e: InputEvent in [press, motion, release]:
		rig._unhandled_input(e)
		controller._unhandled_input(e)
	assert_lt(rig.target.focus.x, start.x, "the board followed the cursor to the right")
	assert_signal_not_emitted(controller, "selection_changed")


func test_battle_starts_fully_zoomed_out() -> void:
	var grid := sandbox.state.grid
	assert_eq(rig.target.zoom, 1.0)
	assert_eq(rig.target.focus, Vector3(grid.width * 0.5, 0.0, grid.height * 0.5))


func test_tap_without_gesture_inspects() -> void:
	watch_signals(controller)
	var at := _screen(_inactive_unit_cell())
	_mouse(at, true)
	_mouse(at, false)
	assert_signal_emitted(controller, "selection_changed")


func test_cancel_tap_drops_the_pending_tap() -> void:
	watch_signals(controller)
	var at := _screen(_inactive_unit_cell())
	_mouse(at, true)
	controller.cancel_tap()
	_mouse(at, false)
	assert_signal_not_emitted(controller, "selection_changed")


func test_pinch_with_still_finger_does_not_tap() -> void:
	watch_signals(controller)
	var at := _screen(_inactive_unit_cell())
	_mouse(at, true)  # finger 0's emulated mouse press
	_finger(0, at, true)
	_finger(1, at + Vector2(150, 0), true)
	_finger(1, at + Vector2(150, 0), false)
	_finger(0, at, false)
	_mouse(at, false)
	assert_signal_not_emitted(controller, "selection_changed")


## Arrow keys pan the camera, so HUD buttons must not take keyboard focus (arrows would also move the focus,
## and a later Space/Enter would press whatever button it landed on).
func test_hud_buttons_never_take_keyboard_focus() -> void:
	var buttons: Array[BaseButton] = []
	var pending: Array[Node] = [sandbox.get_node("SandboxHud")]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is BaseButton:
			buttons.append(node)
		pending.append_array(node.get_children())
	assert_gt(buttons.size(), 3, "the HUD has buttons")
	for button in buttons:
		assert_eq(button.get_focus_mode_with_override(), Control.FOCUS_NONE, "%s can take focus" % button.text)


func test_regenerate_reframes() -> void:
	rig.zoom_at(-0.6, rig.viewport_size() * 0.5)
	var hud := sandbox.get_node("SandboxHud") as SandboxHud
	hud.select_preset(&"open")
	hud.set_map_seed(3)
	hud.select_size(MapSizeClass.LARGE)
	hud._generate_button.pressed.emit()
	await wait_process_frames(3)
	_refresh()
	var grid := sandbox.state.grid
	assert_gt(grid.width, 16, "a bigger board than the demo's")
	assert_eq(rig.target.zoom, 1.0)
	assert_eq(rig.target.focus, Vector3(grid.width * 0.5, 0.0, grid.height * 0.5))
	rig.pan_view(Vector2(1000, 0))
	assert_almost_eq(rig.target.focus.x, grid.width + rig.profile.bounds_margin, 1e-4)


## The apron must fill the screen even fully zoomed out with the focus at a board corner (camera bounds margin).
func test_apron_covers_the_view_at_max_zoom() -> void:
	var style := load("res://client/battle/ground/ground_style.tres") as GroundStyle
	var size := MapSizeClass.size_of(MapSizeClass.LARGE)
	var rows: Array = []
	for y in size.y:
		rows.append(".".repeat(size.x))
	var grid := BattleBuilder.new().map(rows).build().grid
	var profile := rig.profile
	var board := BoardCoords.board_rect(grid)
	var max_distance := maxf(CameraMath.fit_distance(board.size, profile.fov_degrees, profile.fit_margin),
			profile.min_distance)
	var ground := BoardCoords.ground_rect(grid, style.apron_cells)
	var reach := board.grow(profile.bounds_margin)
	var focuses := [reach.position, Vector2(reach.end.x, reach.position.y),
			Vector2(reach.position.x, reach.end.y), reach.end]
	for viewport in [Vector2(1280, 720), Vector2(2400, 1080), Vector2(720, 1280)]:
		for yaw in [0.0, PI * 0.5, PI, PI * 1.5]:
			for corner in focuses:
				var pose := CameraPose.new(Vector3(corner.x, 0.0, corner.y), 1.0, yaw)
				var xform := CameraMath.transform_for(pose, profile, max_distance)
				for screen in [Vector2.ZERO, Vector2(viewport.x, 0.0), Vector2(0.0, viewport.y), viewport]:
					var hit: Variant = CameraMath.ground_under(xform, profile.fov_degrees, viewport, screen)
					var label := "viewport %s yaw %.2f focus %s screen %s" % [viewport, yaw, corner, screen]
					assert_not_null(hit, "ray reaches the ground: " + label)
					if hit != null:
						assert_true(ground.has_point(Vector2(hit.x, hit.z)), "inside the apron: %s -> %s" % [label, hit])
