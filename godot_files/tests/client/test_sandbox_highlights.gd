extends GutTest
## What the sandbox controller highlights (docs/design/combat-ui.md §2): units are footprints (each outlined on its
## own, keyed by its anchor), regions are areas, and the chosen cells are the area layer `destination`, so every
## footprint key on a cell belongs to the unit standing there.

const SCENE := preload("res://client/battle/battle_sandbox.tscn")
const LINE_SHOT := preload("res://data/abilities/line_shot.tres")

var sandbox: BattleSandbox
var controller: SandboxController
var camera: Camera3D
var highlights: HighlightView


func _load(scenario: BattleScenarioDef) -> void:
	sandbox = SCENE.instantiate()
	sandbox.scenario = scenario
	add_child_autofree(sandbox)
	await wait_process_frames(2)
	controller = sandbox.get_node("SandboxController")
	camera = sandbox.get_node("Camera3D")
	highlights = sandbox.get_node("HighlightView")


func _tap(cell: Vector2i) -> void:
	var screen := camera.unproject_position(BoardCoords.cell_center(cell))
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = screen
		controller._unhandled_input(e)


## Row-major, like HighlightView.cells_in.
func _sorted(cells: Array[Vector2i]) -> Array[Vector2i]:
	var out := cells.duplicate()
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


## Every cell of `unit` carries its own footprint key.
func _assert_keyed(unit: BattleUnit, why: String) -> void:
	for cell in unit.cells():
		assert_eq(highlights.key_at(cell), HighlightGrid.footprint_key(unit.anchor), "%s %s" % [why, cell])


func _commander_scenario() -> BattleScenarioDef:
	return BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(1, 1)).with_stats({StatIds.SPEED: 5}).count(4) \
		.unit(2, Vector2i(6, 1)).with_stats({StatIds.SPEED: 3, StatIds.HP: 10}).count(4) \
		.commander(1, {CommanderStatIds.SPEED: 20, CommanderStatIds.MAX_TACTICS_POINTS: 10,
			CommanderStatIds.MAGIC: 1}, [AbilityFixtures.strike()]) \
		.scenario()


func test_active_unit_is_a_footprint_on_active_and_selection() -> void:
	await _load(preload("res://data/scenarios/demo_sandbox.tres"))
	for i in 20:
		if sandbox.state.unit(sandbox.state.turns.active_id()) != null:
			break
		controller.end_turn()  # a commander's turn: no footprint
		await wait_process_frames(2)
	var active := sandbox.state.unit(sandbox.state.turns.active_id())
	assert_not_null(active, "setup: a unit is active")
	assert_eq(highlights.cells_in(HighlightView.LAYER_ACTIVE), _sorted(active.cells()))
	assert_eq(highlights.cells_in(HighlightView.LAYER_SELECTION), _sorted(active.cells()))
	_assert_keyed(active, "active footprint")


##   0 1 2 3 4 5 6 7
## 0 . . . . B . . .     S  unit 1, side 1: shooter (range 6)
## 1 . S . . A . . .     A, B  units 2, 3: 1x1 enemies side by side
## 2 . . . . C C . .     C  unit 4: 2x2 enemy right under them
## 3 . . . . C C . .
func test_each_attackable_enemy_is_its_own_footprint() -> void:
	await _load(BattleBuilder.new().map(["........", "........", "........", "........", "........"]) \
		.unit(1, Vector2i(1, 1)).with_stats({StatIds.ATTACK_RANGE: 6, StatIds.SPEED: 9}).count(5) \
		.unit(2, Vector2i(4, 1)).with_stats({StatIds.SPEED: 3}) \
		.unit(2, Vector2i(4, 0)).with_stats({StatIds.SPEED: 2}) \
		.unit(2, Vector2i(4, 2), 2).with_stats({StatIds.SPEED: 1}) \
		.scenario())
	assert_eq(sandbox.state.turns.active_id(), 1)
	var enemies: Array[BattleUnit] = [sandbox.state.unit(2), sandbox.state.unit(3), sandbox.state.unit(4)]
	var expected: Array[Vector2i] = []
	var keys := {}
	for enemy in enemies:
		expected.append_array(enemy.cells())
		_assert_keyed(enemy, "attackable enemy")
		keys[highlights.key_at(enemy.anchor)] = true
	assert_eq(highlights.cells_in(HighlightView.LAYER_ATTACK_TARGET), _sorted(expected))
	assert_eq(keys.size(), 3, "three outlines, not one merged blob")


func test_cell_targeted_ability_uses_ability_range_not_reach() -> void:
	await _load(BattleBuilder.new().map(["........", "........", "........", "........", "........"]) \
		.unit(1, Vector2i(0, 2), 2).with_stats({StatIds.ATTACK: 9, StatIds.SPEED: 9, StatIds.MAX_ENERGY: 20}) \
		.with_ability(LINE_SHOT).count(3) \
		.unit(2, Vector2i(7, 4)).with_stats({StatIds.HP: 100, StatIds.SPEED: 1}).count(3) \
		.scenario())
	controller.select_ability(&"line_shot")
	assert_eq(highlights.cells_in(HighlightView.LAYER_ABILITY_RANGE).size(), 8 * 5, "every cell can be aimed at")
	assert_eq(highlights.cells_in(HighlightView.LAYER_REACH), [] as Array[Vector2i])
	_tap(Vector2i(4, 2))
	assert_eq(controller._mode, SandboxController.Mode.ABILITY_PREVIEW)
	assert_eq(highlights.cells_in(HighlightView.LAYER_DESTINATION), [Vector2i(4, 2)] as Array[Vector2i],
		"the aimed cell")
	assert_eq(highlights.cells_in(HighlightView.LAYER_TARGET), [] as Array[Vector2i], "no unit is aimed at")


func test_unit_targeted_ability_marks_the_aimed_unit_footprint() -> void:
	await _load(_commander_scenario())
	var enemy := sandbox.state.unit(2)
	controller.select_ability(&"strike")
	assert_eq(highlights.cells_in(HighlightView.LAYER_ATTACK_TARGET), _sorted(enemy.cells()), "valid targets")
	_assert_keyed(enemy, "valid target")
	_tap(enemy.anchor)
	assert_eq(controller._mode, SandboxController.Mode.ABILITY_PREVIEW)
	assert_eq(highlights.cells_in(HighlightView.LAYER_TARGET), _sorted(enemy.cells()))
	assert_eq(highlights.cells_in(HighlightView.LAYER_DESTINATION), [] as Array[Vector2i])
	_assert_keyed(enemy, "aimed unit")


## A 2x2 unit's short move: the destination overlaps its own footprint, which must stay one outline.
func test_move_preview_marks_destination_footprint() -> void:
	await _load(BattleBuilder.new().map(["........", "........", "........", "........", "........"]) \
		.unit(1, Vector2i(1, 1), 2).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(7, 4)).with_stats({StatIds.SPEED: 1}) \
		.scenario())
	var mover := sandbox.state.unit(1)
	_tap(Vector2i(3, 1))
	assert_eq(controller._mode, SandboxController.Mode.PREVIEW)
	var anchor := controller._preview_anchor
	var destination := Footprint.cells(anchor, 2)
	assert_true(destination.any(func(cell: Vector2i) -> bool: return mover.cells().has(cell)),
		"setup: the destination %s overlaps the mover" % anchor)
	assert_eq(highlights.cells_in(HighlightView.LAYER_DESTINATION), _sorted(destination))
	assert_eq(highlights.cells_in(HighlightView.LAYER_TARGET), [] as Array[Vector2i], "no unit is targeted")
	_assert_keyed(mover, "the mover keeps its own outline")


func test_attack_preview_marks_the_enemy_and_the_approach() -> void:
	await _load(BattleBuilder.new().map(["........", "........", "........", "........", "........"]) \
		.unit(1, Vector2i(0, 2)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(4, 2)).with_stats({StatIds.SPEED: 1}) \
		.scenario())
	var enemy := sandbox.state.unit(2)
	_tap(enemy.anchor)
	assert_eq(controller._mode, SandboxController.Mode.ATTACK_PREVIEW)
	assert_false(controller._attack_plan.path.is_empty(), "setup: a melee unit has to approach")
	assert_eq(highlights.cells_in(HighlightView.LAYER_TARGET), _sorted(enemy.cells()))
	_assert_keyed(enemy, "the chosen enemy")
	assert_eq(highlights.cells_in(HighlightView.LAYER_DESTINATION),
		_sorted(Footprint.cells(controller._attack_plan.path.back(), 1)))
