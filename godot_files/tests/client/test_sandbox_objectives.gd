extends GutTest
## Objectives in the real sandbox scene: site markers, the VP panel and its per-side breakdown, the mission
## list and the outcome wording (docs/design/objectives-and-victory.md §2-§3.3, task 9).

const SCENE := preload("res://client/battle/battle_sandbox.tscn")
const TAKE_SITES := preload("res://data/objectives/take_sites.tres")
const DESTROY_ENEMY := preload("res://data/objectives/destroy_enemy.tres")
const SECURE_SITE := preload("res://data/objectives/secure_site.tres")
const HUNT_TYPE := preload("res://data/objectives/hunt_type.tres")

var sandbox: BattleSandbox
var controller: SandboxController


func _load(scenario: BattleScenarioDef) -> void:
	sandbox = SCENE.instantiate()
	sandbox.scenario = scenario
	add_child_autofree(sandbox)
	await wait_process_frames(2)
	controller = sandbox.get_node("SandboxController")


## Waits until the controller has played the submitted events (bounded, so a hang fails instead of stalling).
func _settle() -> void:
	for i in 600:
		if controller._mode != SandboxController.Mode.ANIMATING:
			return
		await wait_process_frames(1)
	fail_test("the controller never finished playing the events")


func _hud() -> SandboxHud:
	return sandbox.get_node("SandboxHud") as SandboxHud


func _sites() -> SitesView:
	return sandbox.get_node("SitesView") as SitesView


## Side 1's trooper (speed 9, acts first) two tiles from site A; side 2 far away. Side 1 takes sites.
func _site_scenario() -> BattleScenarioDef:
	return BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(1, 1)).with_stats({StatIds.SPEED: 9}).count(3) \
		.unit(2, Vector2i(7, 1)).with_stats({StatIds.SPEED: 1}).count(3) \
		.site(&"A", Vector2i(3, 1), "A") \
		.primary(1, TAKE_SITES).primary(2, DESTROY_ENEMY) \
		.secondaries([SECURE_SITE, HUNT_TYPE], 2) \
		.vp_cap(60).round_limit(8) \
		.scenario()


## Side 1 destroys; its trooper one-shots the adjacent enemy stack.
func _kill_scenario() -> BattleScenarioDef:
	return BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(1, 1)).with_stats({StatIds.SPEED: 9, StatIds.ATTACK: 1000}).count(3) \
		.unit(2, Vector2i(2, 1)).with_stats({StatIds.SPEED: 1, StatIds.HP: 1}).count(1) \
		.unit(2, Vector2i(7, 2)).with_stats({StatIds.SPEED: 1}).count(3) \
		.primary(1, DESTROY_ENEMY).primary(2, DESTROY_ENEMY) \
		.vp_cap(60).round_limit(8) \
		.scenario()


func test_the_demo_shows_three_neutral_markers() -> void:
	await _load(load("res://data/scenarios/demo_sandbox.tres"))
	var sites := _sites()
	for id in [&"A", &"B", &"C"]:
		assert_true(sites.has_marker(id), String(id))
		assert_eq(sites.marker_color(id), SitesView.NEUTRAL_COLOR, "unowned is grey")
	assert_false(sites.has_marker(&"D"))


func test_moving_onto_a_site_recolours_its_marker() -> void:
	await _load(_site_scenario())
	var palette := SidePalette.new()
	assert_eq(_sites().marker_color(&"A"), SitesView.NEUTRAL_COLOR)
	controller._confirm([MoveOrder.new(1, [Vector2i(2, 1), Vector2i(3, 1)] as Array[Vector2i])])
	await _settle()
	assert_eq(sandbox.state.objectives.owner_side(&"A"), 1)
	assert_eq(_sites().marker_color(&"A"), palette.color_for(1))


func test_a_scenario_without_objectives_hides_the_panels() -> void:
	await _load(BattleBuilder.new().map(["....", "...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 0)).scenario())
	assert_eq(_sites().get_child_count(), 0)
	assert_false(_hud()._vp_button.visible)
	assert_false(_hud()._missions_box.visible)


func test_the_vp_panel_shows_alliance_totals_after_a_kill() -> void:
	await _load(_kill_scenario())
	var hud := _hud()
	assert_true(hud._vp_button.visible)
	assert_gte(hud._vp_button.custom_minimum_size.y, 52.0, "touch-sized")
	assert_eq(hud._vp_button.text, "VP 0 · 0 (cap 60, round 1/8)")
	controller._confirm([AttackOrder.new(1, 2)])
	await _settle()
	assert_eq(sandbox.state.objectives.side_vp(1), 10)
	assert_eq(hud._vp_button.text, "VP 10 · 0 (cap 60, round 1/8)")


func test_pressing_the_vp_panel_toggles_the_per_side_breakdown() -> void:
	await _load(_kill_scenario())
	var hud := _hud()
	assert_false(hud._vp_breakdown.visible)
	hud._vp_button.pressed.emit()
	assert_true(hud._vp_breakdown.visible)
	assert_eq(hud._vp_breakdown.text, "Side 1: 0 VP\nSide 2: 0 VP")
	controller._confirm([AttackOrder.new(1, 2)])
	await _settle()
	assert_eq(hud._vp_breakdown.text, "Side 1: 10 VP\nSide 2: 0 VP", "refreshed while open")
	hud._vp_button.pressed.emit()
	assert_false(hud._vp_breakdown.visible)


func test_allies_share_one_total_line() -> void:
	var scenario := BattleBuilder.new().map(["....", "...."]) \
		.unit(1, Vector2i(0, 0)).unit(2, Vector2i(1, 0)).unit(3, Vector2i(3, 1)) \
		.alliance([1, 2]).primary(1, DESTROY_ENEMY).primary(2, DESTROY_ENEMY).primary(3, DESTROY_ENEMY) \
		.scenario()
	await _load(scenario)
	var state := sandbox.state
	state.objectives.add_vp(1, 4)  # test setup only: reads through the same queries as play
	state.objectives.add_vp(2, 6)
	_hud().show_objectives(state)
	assert_eq(_hud()._vp_button.text, "VP 10 · 0")
	assert_eq(SandboxHud.describe_vp_breakdown(state), "Side 1: 4 VP\nSide 2: 6 VP\nSide 3: 0 VP")


func test_the_mission_list_shows_the_active_sides_primary_and_two_secondaries() -> void:
	await _load(_site_scenario())
	var hud := _hud()
	var side := sandbox.state.actor(sandbox.state.turns.active_id()).side
	assert_eq(side, 1)
	var lines := PackedStringArray()
	for line: Label in hud._missions_list.get_children():
		if not line.is_queued_for_deletion():
			lines.append(line.text)
	assert_eq(lines.size(), 3, str(lines))
	assert_eq(lines[0], "Primary: Take and hold (5 each)")
	assert_true(lines[1].begins_with("Secure ") or lines[1].begins_with("Destroy an enemy"), lines[1])
	assert_true(lines[1].contains("(+"), lines[1])
	assert_eq(SandboxHud.describe_missions(sandbox.state, 2)[0], "Primary: Destroy the enemy (10 each)")


func test_describe_outcome_for_vp_play() -> void:
	await _load(_site_scenario())
	var state := sandbox.state
	state.objectives.add_vp(1, 62)
	state.objectives.add_vp(2, 20)
	var cap := BattleOutcome.new(PackedInt32Array([1]), BattleOutcome.REASON_VP_CAP)
	assert_eq(SandboxHud.describe_outcome(cap, state), "Side 1 wins by VP cap\nVP: 62 · 20")
	var limit := BattleOutcome.new(PackedInt32Array([2]), BattleOutcome.REASON_ROUND_LIMIT)
	assert_eq(SandboxHud.describe_outcome(limit, state), "Side 2 wins at the round limit\nVP: 62 · 20")
	var draw := BattleOutcome.new(PackedInt32Array(), BattleOutcome.REASON_ROUND_LIMIT)
	assert_eq(SandboxHud.describe_outcome(draw, state), "Draw at the round limit\nVP: 62 · 20")
	var wiped := BattleOutcome.new(PackedInt32Array(), BattleOutcome.REASON_LAST_ALLIANCE)
	assert_eq(SandboxHud.describe_outcome(wiped, state), "Draw, no alliance left standing\nVP: 62 · 20")
	var last := BattleOutcome.new(PackedInt32Array([1, 2]), BattleOutcome.REASON_LAST_ALLIANCE)
	assert_eq(SandboxHud.describe_outcome(last, state), "Sides 1 + 2 win, last alliance standing\nVP: 62 · 20")


func test_describe_outcome_without_vp_play_keeps_the_old_wording() -> void:
	assert_eq(SandboxHud.describe_outcome(BattleOutcome.new(PackedInt32Array([1]), BattleOutcome.REASON_LAST_ALLIANCE)),
		"Side 1 wins")
	assert_eq(SandboxHud.describe_outcome(BattleOutcome.new(PackedInt32Array(), BattleOutcome.REASON_LAST_ALLIANCE)),
		"Draw")


## Playback shows each event's own totals, not the final state's (the state is already final when events play).
func test_vp_panel_follows_the_events_during_playback() -> void:
	await _load(_kill_scenario())
	var hud := _hud()
	var state := sandbox.state
	state.objectives.add_vp(1, 20)  # test setup: the state is already final, as after a submitted order
	var player := BattleEventPlayer.new()
	hud.register_animations(player, state)
	var first: Array[BattleEvent] = [VictoryPointsScoredEvent.new(1, 10, &"destroy_enemy", 1, 10, 10)]
	var second: Array[BattleEvent] = [VictoryPointsScoredEvent.new(1, 10, &"destroy_enemy", 1, 20, 20)]
	await player.play(first)
	assert_eq(hud._vp_button.text, "VP 10 · 0 (cap 60, round 1/8)", "only the first event's total")
	assert_eq(hud._vp_breakdown.text, "Side 1: 10 VP\nSide 2: 0 VP")
	await player.play(second)
	assert_eq(hud._vp_button.text, "VP 20 · 0 (cap 60, round 1/8)")
