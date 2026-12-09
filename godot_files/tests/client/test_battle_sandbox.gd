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


func test_scene_builds_board_and_all_units() -> void:
	assert_not_null(sandbox.state)
	assert_eq(sandbox.get_node("UnitsView").get_child_count(), sandbox.state.sorted_unit_ids().size())
	assert_eq(sandbox.get_node("BoardView").get_child_count(), 5, "one layer per terrain type")


func test_picking_maps_cell_centres_back_to_cells() -> void:
	for cell in [Vector2i(0, 0), Vector2i(15, 11), Vector2i(7, 5), Vector2i(3, 9)]:
		var screen := camera.unproject_position(BoardCoords.cell_center(cell))
		assert_eq(CellPicker.pick(camera, screen, sandbox.state.grid), cell)


func test_tap_select_preview_confirm_moves_the_unit() -> void:
	var trooper := sandbox.state.unit(1)  # side 1 trooper at (1, 8)
	assert_eq(trooper.anchor, Vector2i(1, 8))
	_tap(Vector2i(1, 8))
	_tap(Vector2i(1, 6))
	assert_eq(trooper.anchor, Vector2i(1, 8), "first tap on a destination only previews")
	_tap(Vector2i(1, 6))
	await wait_seconds(1.0)
	assert_eq(trooper.anchor, Vector2i(1, 6))
	assert_eq(sandbox.state.occupancy.unit_at(Vector2i(1, 6)), 1)


func test_tapping_unreachable_cell_deselects_without_moving() -> void:
	var trooper := sandbox.state.unit(1)
	_tap(Vector2i(1, 8))
	_tap(Vector2i(15, 0))
	_tap(Vector2i(15, 0))
	await wait_seconds(0.3)
	assert_eq(trooper.anchor, Vector2i(1, 8))
