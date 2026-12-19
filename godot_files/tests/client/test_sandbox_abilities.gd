extends GutTest
## Active abilities in the real sandbox scene: the ability bar, targeting, preview, confirmation and the
## animations driven by the ability events (docs/design/abilities.md, task 10).

const SCENE := preload("res://client/battle/battle_sandbox.tscn")
const LINE_SHOT := preload("res://data/abilities/line_shot.tres")

var sandbox: BattleSandbox
var controller: SandboxController
var camera: Camera3D


func _load(scenario: BattleScenarioDef) -> void:
	sandbox = SCENE.instantiate()
	sandbox.scenario = scenario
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


func _hud() -> SandboxHud:
	return sandbox.get_node("SandboxHud") as SandboxHud


func _commander_abilities() -> Array[AbilityDef]:
	return [AbilityFixtures.rally(), AbilityFixtures.strike(), AbilityFixtures.bombard(), AbilityFixtures.resurrect()]


## Commander (side 1) with the four skills, TP 10/10, magic 1; a trooper per side.
func _commander_scenario() -> BattleScenarioDef:
	return BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(1, 1)).with_stats({StatIds.SPEED: 5}).count(4) \
		.unit(2, Vector2i(6, 1)).with_stats({StatIds.SPEED: 3, StatIds.HP: 10}).count(4) \
		.commander(1, {CommanderStatIds.SPEED: 20, CommanderStatIds.MAX_TACTICS_POINTS: 10,
			CommanderStatIds.MAGIC: 1}, _commander_abilities()) \
		.scenario()


func _area_count() -> int:
	var highlights := sandbox.get_node("HighlightView") as HighlightView
	return highlights.cells_in(HighlightView.LAYER_ABILITY_AREA).size()


func test_commander_turn_lists_four_abilities_and_strike_shows_its_cost() -> void:
	await _load(_commander_scenario())
	var hud := _hud()
	assert_eq(hud._ability_row.get_child_count(), 4)
	var texts := PackedStringArray()
	for button: Button in hud._ability_row.get_children():
		texts.append(button.text)
		assert_gte(button.custom_minimum_size.y, 52.0, "touch-sized")
	assert_has(texts, "Strike (5 TP)")
	assert_has(texts, "Rally (8 TP)")


func test_strike_previews_then_hits_and_spends_tactics_points() -> void:
	await _load(_commander_scenario())
	var enemy := sandbox.state.unit(2)
	var commander := sandbox.state.commander_of(1)
	controller.select_ability(&"strike")
	assert_eq(controller._mode, SandboxController.Mode.ABILITY_TARGET)
	_tap(Vector2i(6, 1))
	assert_eq(enemy.health.count, 4, "the first tap only previews")
	assert_eq(controller._mode, SandboxController.Mode.ABILITY_PREVIEW)
	assert_string_contains(_hud()._status.text, "dmg")
	assert_eq(_area_count(), 1)
	assert_true(_hud()._tooltip.visible)
	assert_string_contains(_hud()._tooltip.text(), "dmg")
	assert_true(_hud()._tooltip.text().ends_with("Tap again to confirm"), _hud()._tooltip.text())
	_tap(Vector2i(6, 1))
	await wait_seconds(1.5)
	assert_lt(enemy.health.count, 4)
	assert_eq(commander.tactics_points().current, 5)
	assert_string_contains(_hud()._turn_status.text, "TP 5/10")
	assert_eq(sandbox.state.turns.active_id(), commander.id, "Strike is free: the commander still acts")
	assert_eq(controller._mode, SandboxController.Mode.SELECTED)


func test_pressing_the_button_again_or_tapping_off_the_board_cancels() -> void:
	await _load(_commander_scenario())
	controller.select_ability(&"strike")
	_tap(Vector2i(6, 1))
	controller.select_ability(&"strike")
	assert_ne(controller._mode, SandboxController.Mode.ABILITY_TARGET)
	assert_ne(controller._mode, SandboxController.Mode.ABILITY_PREVIEW)
	assert_eq(_area_count(), 0)
	controller.select_ability(&"strike")
	controller._on_tap(Vector2(-5000, -5000))
	assert_eq(controller._mode, SandboxController.Mode.SELECTED, "an off-board tap cancels")


func test_an_unaffordable_ability_is_disabled() -> void:
	await _load(_commander_scenario())
	controller.select_ability(&"resurrect")
	controller.select_ability(&"resurrect")
	var hud := _hud()
	# Spend TP: Strike twice leaves 0, then everything is disabled.
	for i in 2:
		controller.select_ability(&"strike")
		_tap(Vector2i(6, 1))
		_tap(Vector2i(6, 1))
		await wait_seconds(1.5)
	for button: Button in hud._ability_row.get_children():
		assert_true(button.disabled, button.text)


func test_line_shot_aims_at_a_cell_and_ends_the_turn() -> void:
	await _load(BattleBuilder.new().map(["........", "........", "........", "........", "........"]) \
		.unit(1, Vector2i(0, 2), 2).with_stats({StatIds.ATTACK: 9, StatIds.SPEED: 9, StatIds.MAX_ENERGY: 20}) \
		.with_ability(LINE_SHOT).count(3) \
		.unit(2, Vector2i(5, 2)).with_stats({StatIds.HP: 6, StatIds.SPEED: 1}).count(3) \
		.unit(2, Vector2i(7, 4)).with_stats({StatIds.HP: 100, StatIds.SPEED: 1}).count(3) \
		.scenario())
	var hud := _hud()
	var texts := PackedStringArray()
	for button: Button in hud._ability_row.get_children():
		texts.append(button.text)
	assert_eq(texts, PackedStringArray(["Line Shot (15 energy, cd 2)"]))
	controller.select_ability(&"line_shot")
	_tap(Vector2i(3, 2))
	assert_eq(controller._mode, SandboxController.Mode.ABILITY_PREVIEW)
	assert_eq(_area_count(), 6)
	assert_string_contains(hud._status.text, "dmg")
	_tap(Vector2i(3, 2))
	await wait_seconds(1.5)
	assert_null(sandbox.state.unit(2), "the piercing shot wiped out the stack in the line")
	assert_eq(sandbox.state.turns.active_id(), 3, "Line Shot ends the turn")


func test_resurrect_brings_the_unit_view_back() -> void:
	await _load(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(1, 1)).with_stats({StatIds.SPEED: 5, StatIds.HP: 5}).count(1) \
		.unit(1, Vector2i(0, 2)).with_stats({StatIds.SPEED: 4}).count(2) \
		.unit(2, Vector2i(6, 1)).with_stats({StatIds.SPEED: 3, StatIds.ATTACK: 1000, StatIds.ATTACK_RANGE: 8}).count(2) \
		.commander(1, {CommanderStatIds.SPEED: 20, CommanderStatIds.MAX_TACTICS_POINTS: 10,
			CommanderStatIds.MAGIC: 1}, _commander_abilities()) \
		.scenario())
	var units_view := sandbox.get_node("UnitsView") as UnitsView
	var commander := sandbox.state.commander_of(1)
	for i in 20:
		if sandbox.state.turns.active_id() == 3:
			break
		controller.end_turn()
		await wait_process_frames(2)
	_tap(Vector2i(1, 1))
	_tap(Vector2i(1, 1))
	await wait_seconds(1.5)
	assert_false(units_view.has_unit(1), "the stack was destroyed")
	assert_eq(sandbox.state.turns.active_id(), commander.id)
	controller.select_ability(&"resurrect")
	_tap(Vector2i(1, 1))
	assert_string_contains(_hud()._status.text, "Tap again")
	_tap(Vector2i(1, 1))
	await wait_seconds(1.5)
	assert_not_null(sandbox.state.unit(1))
	assert_true(units_view.has_unit(1), "the revived stack has a view again")


func test_aiming_shows_the_ability_description() -> void:
	await _load(_commander_scenario())
	var strike := controller._services.abilities.find(sandbox.state.commander_of(1), &"strike")
	strike.description = "Hits one hostile stack."
	controller.select_ability(&"strike")
	assert_string_contains(_hud()._status.text, "Strike")
	assert_string_contains(_hud()._status.text, "Hits one hostile stack.", "touch users see the description")
	assert_eq(SandboxHud.describe_aiming(strike),
		"Strike: Hits one hostile stack.\nTap a target (tap the ability again to cancel).")


## A full-HP own stack standing on a corpse is no Resurrect target, so a tap there aims at the corpse.
func test_resurrect_tap_falls_back_to_the_corpse_under_a_full_hp_stack() -> void:
	await _load(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(1, 1)).with_stats({StatIds.SPEED: 5}).count(4) \
		.unit(1, Vector2i(0, 2)).with_stats({StatIds.SPEED: 4}).count(2) \
		.unit(2, Vector2i(6, 1)).with_stats({StatIds.SPEED: 3}).count(4) \
		.commander(1, {CommanderStatIds.SPEED: 20, CommanderStatIds.MAX_TACTICS_POINTS: 10,
			CommanderStatIds.MAGIC: 1}, _commander_abilities()) \
		.scenario())
	var state := sandbox.state
	var request := DamageRequest.new(null, state.unit(1))
	request.flat_amount = 1_000_000
	request.ignores_defence = true
	controller._services.damage.deal(state, request)
	assert_not_null(state.corpse(1), "setup: unit 1 is a corpse at (1,1)")
	state.move_unit(state.unit(2), Vector2i(1, 1))  # a full-HP own stack now stands on the corpse
	controller.select_ability(&"resurrect")
	_tap(Vector2i(1, 1))
	assert_eq(controller._mode, SandboxController.Mode.ABILITY_PREVIEW, _hud()._status.text)
	assert_eq(controller._ability_target.unit_id, 1, "the corpse, not the full-HP stack on it")


## The revived stack's view is built from the event (its anchor and count), not from the battle state.
func test_revive_view_follows_the_event() -> void:
	await _load(_commander_scenario())
	var units_view := sandbox.get_node("UnitsView") as UnitsView
	var player := BattleEventPlayer.new()
	UnitEventAnimations.register(player, units_view)
	var died: Array[BattleEvent] = [UnitDiedEvent.new(1, UnitDiedEvent.NO_KILLER)]
	await player.play(died)
	assert_false(units_view.has_unit(1))
	var revived: Array[BattleEvent] = [UnitRevivedEvent.new(1, Vector2i(3, 2), 2, 4)]
	await player.play(revived)
	assert_true(units_view.has_unit(1))
	assert_eq(units_view.view(1).position, units_view.position_for(1, Vector2i(3, 2)), "at the event's anchor")
	assert_string_contains(units_view.view(1).label_text(), "x2", "with the event's count")


func test_describe_ability_cost_wording() -> void:
	assert_eq(SandboxHud.describe_ability_cost(AbilityFixtures.strike()), "5 TP")
	assert_eq(SandboxHud.describe_ability_cost(LINE_SHOT), "15 energy, cd 2")
	var free := AbilityFixtures.active(&"free", AbilityFixtures.unit_targeting(TargetFilter.Relation.HOSTILE),
		[AbilityFixtures.grant_extra_turn()], [], false)
	assert_eq(SandboxHud.describe_ability_cost(free), "free")
