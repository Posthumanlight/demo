extends GutTest
## End-to-end: the real sandbox scene, driven by synthetic taps projected through its camera.

const SCENE := preload("res://client/battle/battle_sandbox.tscn")

var sandbox: BattleSandbox
var controller: SandboxController
var camera: Camera3D


func before_each() -> void:
	sandbox = SCENE.instantiate()
	add_child_autofree(sandbox)
	await wait_process_frames(2)
	controller = sandbox.get_node("SandboxController")
	camera = sandbox.get_node("Camera3D")


func _tap(cell: Vector2i) -> void:
	var screen := camera.unproject_position(BoardCoords.cell_center(cell))
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = screen
		controller._unhandled_input(e)


## Presses End turn until `unit_id` is the active unit (hot-seat: any side can be driven).
func _end_turns_until(unit_id: int) -> void:
	for i in 20:
		if sandbox.state.turns.active_id() == unit_id:
			return
		controller.end_turn()
		await wait_process_frames(2)
	fail_test("unit %d never became active" % unit_id)


func test_battle_starts_with_the_fastest_unit_selected() -> void:
	# Demo speeds: gunship 9, veteran 7, troopers 6, magi noviate 5 (id 8), walker 4, titan 2; commanders
	# (ids 9, 10) join the order.
	assert_eq(sandbox.state.turns.round_number, 1)
	assert_eq(sandbox.state.turns.order, [4, 3, 9, 1, 10, 5, 6, 8, 2, 7])
	assert_eq(sandbox.state.turns.active_id(), 4)
	assert_eq(controller._selected, sandbox.state.unit(4))
	var hud := sandbox.get_node("SandboxHud") as SandboxHud
	assert_eq(hud._round.text, "Round 1")
	assert_false(hud._end_turn.disabled)


func test_end_turn_button_passes_to_the_next_unit() -> void:
	var hud := sandbox.get_node("SandboxHud") as SandboxHud
	hud._end_turn.pressed.emit()
	await wait_process_frames(2)
	assert_eq(sandbox.state.turns.active_id(), 3)
	assert_eq(controller._selected, sandbox.state.unit(3))


func test_inactive_units_can_be_inspected_but_not_moved() -> void:
	var trooper := sandbox.state.unit(1)
	_tap(Vector2i(1, 8))
	assert_eq(controller._selected, trooper, "tapping shows the unit")
	_tap(Vector2i(1, 6))
	_tap(Vector2i(1, 6))
	await wait_seconds(0.5)
	assert_eq(trooper.anchor, Vector2i(1, 8), "only the active unit takes orders")
	assert_eq(controller._selected, sandbox.state.unit(4), "tapping empty ground goes back to the active unit")


func test_scene_builds_board_and_all_units() -> void:
	assert_not_null(sandbox.state)
	assert_eq(sandbox.get_node("UnitsView").get_child_count(), sandbox.state.sorted_unit_ids().size())
	assert_eq(sandbox.get_node("BoardView").get_child_count(), 6, "one layer per terrain type (forest included)")


func test_picking_maps_cell_centres_back_to_cells() -> void:
	for cell in [Vector2i(0, 0), Vector2i(15, 11), Vector2i(7, 5), Vector2i(3, 9)]:
		var screen := camera.unproject_position(BoardCoords.cell_center(cell))
		assert_eq(CellPicker.pick(camera, screen, sandbox.state.grid), cell)


func test_tap_select_preview_confirm_moves_the_unit() -> void:
	var trooper := sandbox.state.unit(1)  # side 1 trooper at (1, 8)
	assert_eq(trooper.anchor, Vector2i(1, 8))
	await _end_turns_until(1)
	_tap(Vector2i(1, 6))
	assert_eq(trooper.anchor, Vector2i(1, 8), "first tap on a destination only previews")
	_tap(Vector2i(1, 6))
	await wait_seconds(1.0)
	assert_eq(trooper.anchor, Vector2i(1, 6))
	assert_eq(sandbox.state.occupancy.unit_at(Vector2i(1, 6)), 1)
	assert_false(sandbox.state.turns.can_move(), "one move per turn")
	assert_eq(sandbox.state.turns.active_id(), 1, "moving doesn't end the turn")


func test_tapping_unreachable_cell_deselects_without_moving() -> void:
	var trooper := sandbox.state.unit(1)
	await _end_turns_until(1)
	_tap(Vector2i(15, 0))
	_tap(Vector2i(15, 0))
	await wait_seconds(0.3)
	assert_eq(trooper.anchor, Vector2i(1, 8))
