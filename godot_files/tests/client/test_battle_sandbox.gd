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


## How many distinct raised terrain types the live grid has (each is one block layer of the BoardView).
func _raised_terrain_types() -> int:
	var palette := TerrainPalette.new()
	var seen: Dictionary = {}
	var grid := sandbox.state.grid
	for y in grid.height:
		for x in grid.width:
			var id := grid.terrain_at(Vector2i(x, y)).id
			if palette.height_for(id) > 0:
				seen[id] = true
	return seen.size()


func test_scene_builds_board_and_all_units() -> void:
	assert_not_null(sandbox.state)
	assert_eq(sandbox.get_node("UnitsView").get_child_count(), sandbox.state.sorted_unit_ids().size())
	assert_eq(sandbox.get_node("BoardView").get_child_count(), 1 + _raised_terrain_types(), "the ground plus one block layer per raised terrain type")


func test_picking_maps_cell_centres_back_to_cells() -> void:
	for cell in [Vector2i(0, 0), Vector2i(15, 11), Vector2i(7, 5), Vector2i(3, 9)]:
		var screen := camera.unproject_position(BoardCoords.cell_center(cell))
		assert_eq(CellPicker.pick(camera, screen, sandbox.state.grid), cell)


func test_tap_select_preview_confirm_moves_the_unit() -> void:
	var assassin := sandbox.state.unit(2)  # side 1 assassin at (1, 8)
	assert_eq(assassin.anchor, Vector2i(1, 8))
	await _end_turns_until(2)
	_tap(Vector2i(1, 6))
	assert_eq(assassin.anchor, Vector2i(1, 8), "first tap on a destination only previews")
	_tap(Vector2i(1, 6))
	await wait_seconds(1.0)
	assert_eq(assassin.anchor, Vector2i(1, 6))
	assert_eq(sandbox.state.occupancy.unit_at(Vector2i(1, 6)), 2)
	assert_false(sandbox.state.turns.can_move(), "one move per turn")
	assert_eq(sandbox.state.turns.active_id(), 2, "moving doesn't end the turn")


func test_tapping_unreachable_cell_deselects_without_moving() -> void:
	var assassin := sandbox.state.unit(2)
	await _end_turns_until(2)
	_tap(Vector2i(15, 0))
	_tap(Vector2i(15, 0))
	await wait_seconds(0.3)
	assert_eq(assassin.anchor, Vector2i(1, 8))
