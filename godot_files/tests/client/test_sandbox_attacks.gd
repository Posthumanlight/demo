extends GutTest
## End-to-end attacks and turns in the real sandbox scene, on a small controlled scenario
## (tap enemy -> preview -> tap again -> move if needed, attack; animations from events).
##
##   0 1 2 3 4 5 6 7
## 0 . . . G . . . .     R  unit 1, side 1, speed 9: 10 shooters (attack 3, range 4)
## 1 . R . . . . . .     W  unit 2, side 1, speed 8: 2 walkers (2x2, melee, attack 12, move 4)
## 2 . . . . T . . .     T  unit 3, side 2, speed 2: 6 targets (hp 14, defence 2)
## 3 . W W . . . . .     G  unit 4, side 2, speed 1: 1 gunship-like stack (hp 45, defence 4)
## 4 . W W . . . . .
## Turn order each round: 1, 2, 3, 4.

const SCENE := preload("res://client/battle/battle_sandbox.tscn")

var sandbox: BattleSandbox
var controller: SandboxController
var camera: Camera3D


func before_each() -> void:
	await _load(BattleBuilder.new().map(["........", "........", "........", "........", "........", "........"]) \
		.unit(1, Vector2i(1, 1)).with_stats({StatIds.ATTACK: 3, StatIds.ATTACK_RANGE: 4, StatIds.SPEED: 9}).count(10) \
		.unit(1, Vector2i(1, 3), 2, 4).with_stats({StatIds.ATTACK: 12, StatIds.HP: 60, StatIds.SPEED: 8}).count(2) \
		.unit(2, Vector2i(4, 2)).with_stats({StatIds.HP: 14, StatIds.DEFENCE: 2, StatIds.SPEED: 2}).count(6) \
		.unit(2, Vector2i(3, 0)).with_stats({StatIds.HP: 45, StatIds.DEFENCE: 4, StatIds.SPEED: 1}).count(1) \
		.scenario())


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


## Presses End turn until `unit_id` is the active unit.
func _end_turns_until(unit_id: int) -> void:
	for i in 20:
		if sandbox.state.turns.active_id() == unit_id:
			return
		controller.end_turn()
		await wait_process_frames(2)
	fail_test("unit %d never became active" % unit_id)


func test_tap_enemy_previews_then_attacks_and_ends_the_turn() -> void:
	var target := sandbox.state.unit(3)
	assert_eq(sandbox.state.turns.active_id(), 1)
	_tap(Vector2i(4, 2))
	assert_eq(target.health.count, 6, "first tap on an enemy only previews")
	# 30 damage, defence 2: floor(30 * 100 / 102) = 29 of 84 HP -> 2 killed.
	assert_string_contains(_hud()._status.text, "29 dmg, kills 2 of 6")
	assert_true(_hud()._tooltip.visible, "the preview is in the tooltip beside the target")
	assert_eq(_hud()._tooltip.text(), "29 dmg, kills 2 of 6\nTap again to attack")
	_tap(Vector2i(4, 2))
	assert_false(_hud()._tooltip.visible, "confirming hides it")
	await wait_seconds(1.5)
	assert_eq(target.health.count, 4)
	assert_eq(sandbox.state.unit(1).anchor, Vector2i(1, 1), "a ranged unit in range doesn't move")
	assert_eq(sandbox.state.turns.active_id(), 2, "the attack ended the turn")
	assert_eq(controller._selected, sandbox.state.unit(2), "the next active unit is selected")


func test_killing_a_stack_removes_it_from_board_and_view() -> void:
	var units_view := sandbox.get_node("UnitsView") as UnitsView
	assert_true(units_view.has_unit(4))
	for i in 2:  # 28 damage per volley against 45 HP; one volley per round
		await _end_turns_until(1)
		_tap(Vector2i(3, 0))
		_tap(Vector2i(3, 0))
		await wait_seconds(1.5)
	assert_null(sandbox.state.unit(4))
	assert_not_null(sandbox.state.corpse(4))
	assert_false(units_view.has_unit(4))
	assert_eq(sandbox.state.occupancy.unit_at(Vector2i(3, 0)), OccupancyMap.EMPTY)
	assert_eq(sandbox.state.turns.round_number, 2)


func test_melee_unit_walks_up_to_its_target_before_attacking() -> void:
	var walker := sandbox.state.unit(2)
	var target := sandbox.state.unit(3)
	await _end_turns_until(2)
	_tap(Vector2i(4, 2))
	var plan := controller._attack_plan
	assert_false(plan.path.is_empty(), "the preview plans a move first")
	var planned_anchor := plan.anchor
	_tap(Vector2i(4, 2))
	await wait_seconds(2.0)
	assert_ne(walker.anchor, Vector2i(1, 3), "the walker moved")
	assert_eq(walker.anchor, planned_anchor, "it attacked from the anchor the preview was computed for")
	assert_eq(Footprint.distance(walker.anchor, walker.size(), target.anchor, target.size()), 1)
	assert_lt(target.health.count, 6)


func test_ally_tap_inspects_instead_of_attacking() -> void:
	_tap(Vector2i(1, 3))
	await wait_process_frames(1)
	assert_eq(sandbox.state.unit(2).health.count, 2)
	assert_eq(controller._selected, sandbox.state.unit(2))
	assert_eq(sandbox.state.turns.active_id(), 1, "inspecting doesn't change the turn")


func test_turn_feed_lists_the_round() -> void:
	var hud := _hud()
	assert_eq(hud._round.text, "Round 1")
	await wait_process_frames(1)
	hud.turn_feed.set_expanded(true)
	assert_eq(hud.turn_feed.shown_actor_ids().size(), 4)
	await _end_turns_until(3)
	await _end_turns_until(1)
	assert_eq(hud._round.text, "Round 2")


func test_wiping_out_the_enemy_ends_the_battle() -> void:
	await _load(BattleBuilder.new().map(["....", "...."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK: 100, StatIds.SPEED: 9}).count(5) \
		.unit(2, Vector2i(1, 0)).with_stats({StatIds.SPEED: 1}).count(1) \
		.scenario())
	_tap(Vector2i(1, 0))
	_tap(Vector2i(1, 0))
	await wait_seconds(1.5)
	assert_true(sandbox.state.is_over())
	var hud := _hud()
	assert_true(hud._result.visible)
	assert_eq(hud._result.text, "Side 1 wins")
	assert_true(hud._end_turn.disabled)
	assert_null(controller._selected)


func test_outcome_wording() -> void:
	assert_eq(SandboxHud.describe_outcome(BattleOutcome.new(PackedInt32Array([1]), &"x")), "Side 1 wins")
	assert_eq(SandboxHud.describe_outcome(BattleOutcome.new(PackedInt32Array([2, 1]), &"x")), "Sides 1 + 2 win")
	assert_eq(SandboxHud.describe_outcome(BattleOutcome.new(PackedInt32Array(), &"x")), "Draw")


func test_preview_wording() -> void:
	var p := DamagePreview.new()
	p.normal = DamageBreakdown.new()
	p.normal.amount = 65
	p.critical = DamageBreakdown.new()
	p.critical.amount = 97
	p.kills_normal = 5
	p.kills_critical = 8
	p.target_count = 8
	p.crit_chance = 20
	assert_eq(SandboxHud.describe_preview(p), "65 dmg, kills 5 of 8 | crit 20 %: 97 dmg, kills 8")
	p.crit_chance = 0
	assert_eq(SandboxHud.describe_preview(p), "65 dmg, kills 5 of 8")
	p.crit_chance = 100
	assert_eq(SandboxHud.describe_preview(p), "crit 100 %: 97 dmg, kills 8")
	assert_eq(SandboxHud.attack_tip_text(p, true), "crit 100 %: 97 dmg, kills 8", "hovered: one click confirms")
	assert_eq(SandboxHud.attack_tip_text(p, false), "crit 100 %: 97 dmg, kills 8\nTap again to attack")


func test_preview_lists_anti_infantry_and_unit_info_shows_tags() -> void:
	var infantry: Array[StringName] = [&"infantry", &"human"]
	await _load(BattleBuilder.new().map(["......", "......"]) \
		.unit(1, Vector2i(0, 0), 2).with_stats({StatIds.ATTACK: 9, StatIds.ATTACK_RANGE: 5, StatIds.SPEED: 9}) \
		.with_ability(preload("res://data/abilities/anti_infantry.tres")) \
		.unit(2, Vector2i(4, 0), 1, 5, UnitDef.MODE_GROUND, infantry).with_stats({StatIds.HP: 10}).count(10) \
		.scenario())
	var hud := _hud()
	assert_string_contains(hud._info.text, "Abilities: Anti-Infantry")
	_tap(Vector2i(4, 0))
	assert_string_contains(hud._status.text, "18 dmg", "9 attack +100 % vs [Infantry]")
	assert_string_contains(hud._status.text, "Anti-Infantry: +100 % attack")
	controller._select(sandbox.state.unit(2))  # inspect the target
	assert_string_contains(hud._info.text, "[Infantry]")
	assert_string_contains(hud._info.text, "[Human]")


func test_trace_wording() -> void:
	var trace := ValueTrace.new()
	trace.add(&"percent", &"attack", &"ability:anti_infantry", 100, 18, 36)
	trace.add(&"defence", &"", &"", 2, 36, 35)
	trace.add(&"hook", &"", &"shield", -10, 35, 25)
	trace.add(&"taken", &"", &"", 100, 35, 35)
	assert_eq(SandboxHud.describe_trace(trace, null),
		PackedStringArray(["ability:anti_infantry: +100 % attack", "Defence 2: 36 -> 35", "shield: 35 -> 25 damage"]))

func _commander_scenario() -> BattleScenarioDef:
	return BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(1, 1)).with_stats({StatIds.SPEED: 5}).count(4) \
		.unit(2, Vector2i(6, 1)).with_stats({StatIds.SPEED: 3}).count(4) \
		.commander(1, {CommanderStatIds.SPEED: 20, CommanderStatIds.MAX_TACTICS_POINTS: 10}) \
		.scenario()


func test_commander_turn_shows_in_the_turn_feed_and_ends_with_the_button() -> void:
	await _load(_commander_scenario())
	var hud := _hud()
	var commander := sandbox.state.commander_of(1)
	assert_eq(sandbox.state.turns.active_id(), commander.id)
	await wait_process_frames(1)
	assert_eq(hud.turn_feed.shown_actor_ids()[0], commander.id, "the commander leads the turn feed")
	assert_true((hud.turn_feed.icons()[0] as ActorIcon).is_commander_badge_shown())
	assert_true(hud._turn_status.text.begins_with("Commander's turn: TP 10/10"), hud._turn_status.text)
	assert_null(controller._selected, "a commander's turn selects no unit")
	assert_string_contains(hud._info.text, "Tactics Points: 10/10")
	assert_false(controller._is_commanding(), "taps only inspect on a commander's turn")
	_tap(Vector2i(1, 1))
	assert_eq(controller._selected, sandbox.state.unit(1), "tapping a unit inspects it")
	assert_false(controller._is_commanding())
	controller.end_turn()
	await wait_process_frames(2)
	var active := sandbox.state.turns.active_id()
	assert_ne(active, commander.id)
	assert_eq(controller._selected, sandbox.state.unit(active), "a unit is active and selected")


func test_describe_actor_wording() -> void:
	await _load(_commander_scenario())
	var state := sandbox.state
	var unit := state.unit(1)
	assert_eq(SandboxHud.describe_actor(unit), "%s x4  #1" % unit.display_name())
	var c := state.commander_of(1)
	assert_eq(SandboxHud.describe_actor(c), "[Cmd] %s  #%d" % [c.display_name(), c.id])
