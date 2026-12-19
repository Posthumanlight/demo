extends GutTest
## Desktop hover previews and the pointer tooltip in the real sandbox scene (docs/design/combat-ui.md §4):
## hovering an enemy previews the attack at the cursor and one click attacks; touch keeps tap-to-preview with the
## tip pinned beside the target; rejections show at the pointer; End-turn rejections only in the (debug) status.
##
##   0 1 2 3 4 5 6 7 8 9
## 0 . . . . . . . . . .     R  unit 1, side 1, speed 9: 10 shooters (attack 3, range 3, move 1)
## 1 R . . T . . . . . F     T  unit 2, side 2, speed 2: 6 targets (hp 14, defence 2), in range
## 2 . . . . . . . . . .     F  unit 3, side 2, speed 1: out of range even after a move
## Turn order each round: 1, 2, 3.

const SCENE := preload("res://client/battle/battle_sandbox.tscn")
const LINE_SHOT := preload("res://data/abilities/line_shot.tres")
const SHOOTER := Vector2i(0, 1)
const TARGET := Vector2i(3, 1)
const FAR := Vector2i(9, 1)
const EMPTY := Vector2i(1, 2)

var sandbox: BattleSandbox
var controller: SandboxController
var camera: Camera3D


func before_each() -> void:
	await _load(BattleBuilder.new().map(["..........", "..........", ".........."]) \
		.unit(1, SHOOTER, 1, 1).with_stats({StatIds.ATTACK: 3, StatIds.ATTACK_RANGE: 3, StatIds.SPEED: 9}).count(10) \
		.unit(2, TARGET).with_stats({StatIds.HP: 14, StatIds.DEFENCE: 2, StatIds.SPEED: 2}).count(6) \
		.unit(2, FAR).with_stats({StatIds.HP: 14, StatIds.SPEED: 1}).count(6) \
		.scenario())


func _load(scenario: BattleScenarioDef) -> void:
	sandbox = SCENE.instantiate()
	sandbox.scenario = scenario
	add_child_autofree(sandbox)
	await wait_process_frames(2)
	controller = sandbox.get_node("SandboxController")
	camera = sandbox.get_node("Camera3D")


func _screen(cell: Vector2i) -> Vector2:
	return camera.unproject_position(BoardCoords.cell_center(cell))


## Mouse motion over `cell` through the controller's input path (device 0 = a real mouse).
func _hover(cell: Vector2i, device := 0, button_mask := 0) -> void:
	_hover_at(_screen(cell), device, button_mask)


func _hover_at(position: Vector2, device := 0, button_mask := 0) -> void:
	var e := InputEventMouseMotion.new()
	e.device = device
	e.button_mask = button_mask
	e.position = position
	controller._unhandled_input(e)


func _tap(cell: Vector2i) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = _screen(cell)
		controller._unhandled_input(e)


func _hud() -> SandboxHud:
	return sandbox.get_node("SandboxHud") as SandboxHud


func _tip() -> PointerTooltip:
	return _hud()._tooltip


func _area_count() -> int:
	var highlights := sandbox.get_node("HighlightView") as HighlightView
	return highlights.cells_in(HighlightView.LAYER_ABILITY_AREA).size()


func test_hover_enemy_previews_attack_and_click_attacks_once() -> void:
	var target := sandbox.state.unit(2)
	watch_signals(controller)
	_hover(TARGET)
	assert_eq(controller._mode, SandboxController.Mode.ATTACK_PREVIEW)
	assert_signal_emit_count(controller, "attack_previewed", 1)
	var params: Array = get_signal_parameters(controller, "attack_previewed")
	assert_eq(params[2], _screen(TARGET), "anchored at the cursor")
	assert_true(params[3], "hovered")
	assert_true(_tip().visible)
	assert_string_contains(_tip().text(), "29 dmg, kills 2 of 6")
	assert_false(_tip().text().contains("Tap again"), "a click confirms at once: no tap hint")
	_hover(TARGET)
	assert_signal_emit_count(controller, "attack_previewed", 1, "moving within the same enemy does not re-preview")
	_tap(TARGET)
	assert_false(_tip().visible, "the tip hides on confirm")
	await wait_seconds(1.5)
	assert_eq(target.health.count, 4, "one click, one attack")
	assert_eq(sandbox.state.turns.active_id(), 2, "the attack ended the turn")


func test_hover_off_enemy_clears_preview() -> void:
	watch_signals(controller)
	_hover(TARGET)
	assert_eq(controller._mode, SandboxController.Mode.ATTACK_PREVIEW)
	_hover(EMPTY)
	assert_eq(controller._mode, SandboxController.Mode.SELECTED)
	assert_signal_emitted(controller, "preview_cleared")
	assert_false(_tip().visible)
	assert_eq(controller._attack_target_id, SandboxController.NO_TARGET)
	var highlights := sandbox.get_node("HighlightView") as HighlightView
	assert_eq(highlights.cells_in(HighlightView.LAYER_TARGET).size(), 0, "the target outline is gone")


func test_hover_out_of_range_shows_rejection_tip() -> void:
	var state := sandbox.state
	var expected := AttackPlanner.plan(state, controller._services.pathfinder, state.unit(1), state.unit(3)).message
	assert_ne(expected, "", "setup: the far enemy can't be attacked")
	watch_signals(controller)
	_hover(FAR)
	assert_eq(controller._mode, SandboxController.Mode.SELECTED, "a rejection changes no mode")
	assert_true(_tip().visible)
	assert_eq(_tip().text(), "Can't reach an attack position", "the player's wording (RejectionText)")
	assert_eq(_hud()._status.text, expected, "the developer message stays in the debug status")
	var params: Array = get_signal_parameters(controller, "order_rejected")
	assert_eq(params[1], _screen(FAR), "at the cursor")
	_hover(FAR)
	assert_signal_emit_count(controller, "order_rejected", 1, "not repeated while the cursor stays on it")


func test_hover_ignored_while_animating() -> void:
	_hover(TARGET)
	_tap(TARGET)
	assert_eq(controller._mode, SandboxController.Mode.ANIMATING)
	assert_false(_tip().visible)
	watch_signals(controller)
	_hover(FAR)
	_hover(TARGET)
	assert_signal_not_emitted(controller, "attack_previewed")
	assert_signal_not_emitted(controller, "order_rejected")
	assert_false(_tip().visible)
	assert_eq(controller._mode, SandboxController.Mode.ANIMATING)
	await wait_seconds(1.5)


func test_hover_with_button_held_is_ignored() -> void:
	watch_signals(controller)
	_hover(TARGET, 0, MOUSE_BUTTON_MASK_RIGHT)
	_hover(FAR, 0, MOUSE_BUTTON_MASK_LEFT)
	assert_eq(controller._mode, SandboxController.Mode.SELECTED)
	assert_signal_not_emitted(controller, "attack_previewed")
	assert_signal_not_emitted(controller, "order_rejected")
	assert_false(_tip().visible)


func test_touch_drag_does_not_preview() -> void:
	watch_signals(controller)
	_hover(TARGET, InputEvent.DEVICE_ID_EMULATION, MOUSE_BUTTON_MASK_LEFT)
	_hover(TARGET, InputEvent.DEVICE_ID_EMULATION)
	_hover(FAR, InputEvent.DEVICE_ID_EMULATION)
	assert_eq(controller._mode, SandboxController.Mode.SELECTED)
	assert_signal_not_emitted(controller, "attack_previewed")
	assert_signal_not_emitted(controller, "order_rejected")
	assert_false(_tip().visible)


func test_tap_preview_pins_tip_beside_target() -> void:
	var target := sandbox.state.unit(2)
	watch_signals(controller)
	_tap(TARGET)
	assert_eq(controller._mode, SandboxController.Mode.ATTACK_PREVIEW)
	var params: Array = get_signal_parameters(controller, "attack_previewed")
	var pinned := camera.unproject_position(BoardCoords.footprint_center(target.anchor, target.size()) \
		+ Vector3.UP * SandboxController.TIP_LIFT)
	assert_eq(params[2], pinned, "pinned above the target's footprint")
	assert_false(params[3], "not hovered")
	assert_true(_tip().visible)
	assert_string_contains(_tip().text(), "29 dmg, kills 2 of 6")
	assert_string_contains(_tip().text(), "Tap again to attack")
	assert_false(_tip()._follow, "a pinned tip does not follow the mouse")
	_hover(FAR)
	assert_eq(controller._attack_target_id, 2, "hover is ignored while a tapped preview is shown")
	assert_signal_not_emitted(controller, "order_rejected")
	# A tap on an enemy it can't attack: the rejection shows where the tap landed.
	_tap(FAR)
	params = get_signal_parameters(controller, "order_rejected")
	assert_eq(params[1], _screen(FAR))
	assert_true(_tip().visible)
	assert_eq(_tip().text(), RejectionText.NO_ATTACK_POSITION, "player text, not the sim's message")
	assert_eq(_hud()._status.text, params[0], "the developer message in the debug status")


func test_hover_ability_target_previews_area() -> void:
	await _load(BattleBuilder.new().map(["........", "........", "........", "........", "........"]) \
		.unit(1, Vector2i(0, 2), 2).with_stats({StatIds.ATTACK: 9, StatIds.SPEED: 9, StatIds.MAX_ENERGY: 20}) \
		.with_ability(LINE_SHOT).count(3) \
		.unit(2, Vector2i(5, 2)).with_stats({StatIds.HP: 6, StatIds.SPEED: 1}).count(3) \
		.unit(2, Vector2i(7, 4)).with_stats({StatIds.HP: 100, StatIds.SPEED: 1}).count(3) \
		.scenario())
	controller.select_ability(&"line_shot")
	watch_signals(controller)
	_hover(Vector2i(3, 2))
	assert_eq(controller._mode, SandboxController.Mode.ABILITY_PREVIEW)
	assert_eq(_area_count(), 6)
	var params: Array = get_signal_parameters(controller, "ability_previewed")
	assert_eq(params[2], _screen(Vector2i(3, 2)))
	assert_true(params[3], "hovered")
	assert_true(_tip().visible)
	assert_string_contains(_tip().text(), "dmg")
	assert_false(_tip().text().contains("Tap again"))
	_hover_at(Vector2(-5000, -5000))  # off the board
	assert_eq(controller._mode, SandboxController.Mode.ABILITY_TARGET, "leaving the target drops the preview")
	assert_eq(_area_count(), 0)
	assert_signal_emitted(controller, "preview_cleared")
	assert_false(_tip().visible)
	_hover(Vector2i(3, 2))
	_tap(Vector2i(3, 2))
	await wait_seconds(1.5)
	assert_null(sandbox.state.unit(2), "one click fired the hovered shot")


func test_end_turn_rejection_goes_to_status_only() -> void:
	watch_signals(controller)
	controller._confirm([EndTurnOrder.new(3)])  # not the active unit: rejected
	await wait_process_frames(2)
	var params: Array = get_signal_parameters(controller, "order_rejected")
	assert_eq(params[1], SandboxController.NO_ANCHOR)
	assert_ne(String(params[0]), "")
	assert_eq(_hud()._status.text, params[0], "the reason is in the debug status")
	assert_false(_tip().visible, "no pointer: no tooltip")
	controller.select_ability(&"nope")
	params = get_signal_parameters(controller, "order_rejected")
	assert_eq(params[1], SandboxController.NO_ANCHOR)
	assert_false(_tip().visible)


## The same armies on the same board with deploy zones: a rebuild into it opens turn 0, where no turn change hides
## the tooltip (the Generate case).
func _zoned_scenario() -> BattleScenarioDef:
	var west: Array = []
	var east: Array = []
	for y in 3:
		for x in 3:
			west.append(Vector2i(x, y))
			east.append(Vector2i(x + 7, y))
	return BattleBuilder.new().map(["..........", "..........", ".........."]) 		.unit(1, SHOOTER).count(10).unit(2, Vector2i(8, 1)).count(6) 		.deploy_zone([1], west).deploy_zone([2], east).scenario()


func test_rebuild_hides_the_tip() -> void:
	var original := sandbox.current_scenario
	_tap(TARGET)
	assert_true(_tip().visible, "setup: a tapped preview pins the tip")
	assert_true(sandbox.start_battle(_zoned_scenario(), 2))
	assert_true(sandbox.state.deployment.is_open(), "setup: the new battle opens in turn 0")
	assert_false(_tip().visible, "a rebuilt battle drops the old battle's tip")
	assert_true(sandbox.start_battle(original, 1))
	await wait_process_frames(2)
	controller = sandbox.get_node("SandboxController")
	assert_eq(controller._mode, SandboxController.Mode.SELECTED, "setup: the restarted battle waits for orders")
	_hover(TARGET)
	assert_true(_tip().visible, "setup: hovering shows a tip")
	assert_true(_tip()._follow, "setup: a hover tip follows the cursor")
	assert_true(sandbox.start_battle(_zoned_scenario(), 2))
	assert_false(_tip().visible)
	assert_false(_tip()._follow, "it no longer trails the cursor")
	await wait_process_frames(2)
