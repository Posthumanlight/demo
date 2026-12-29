extends GutTest
## The HUD of a match on the adventure map (docs/ui/match-screen.md §3).

const WINDOWS: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1560, 720), Vector2i(1280, 720)]

var _rules := AdventureRules.load_default()
var _palette := SidePalette.new()
var _visuals := HeroVisualCatalog.load_default()
var _fixture: OptionsFixture
var _hud: MatchHud
var _play: MatchDriver


func before_each() -> void:
	_fixture = OptionsFixture.new()
	_fixture.install(get_tree())
	_play = MatchDriver.new(MatchFixtures.state(_rules))
	_hud = add_child_autofree(MatchHud.new())
	_show(1)
	await wait_process_frames(2)


func after_each() -> void:
	_fixture.restore()
	await wait_process_frames(1)


func _show(player: int) -> void:
	_hud.show_player(_play.adventure, _play.view(player), player, _palette, _visuals)


func _press(text: String) -> void:
	await wait_process_frames(2)  # a part that just appeared needs its place
	var button := UiDriver.button(_hud, text)
	assert_not_null(button, "no button '%s'" % text)
	if button != null:
		UiDriver.press(button)
		await wait_process_frames(1)


func _route(target: Vector2i) -> HeroRoute:
	return AdventureServices.create_default().planner.plan(_play.view(1), _play.view(1).hero(1), target)


func _to_sequential_turns() -> void:
	_play.race_for_the_mine()
	_play.end_all([1, 2, 3])


## With everything shown that can be shown, and a full purse.
func test_nothing_overlaps() -> void:
	_to_sequential_turns()
	_play.view(1).player(1).gain(&"gold", 1234567)
	_play.view(1).player(1).gain(&"manpower", 98765)
	for i in 7:
		_play.view(1).hero(1).army.stacks.append(ArmyStack.create(&"assassin", 99999))
	_play.view(1).hero(1).experience = 1 << 40
	_show(1)
	_hud.show_hero(_play.view(1), 1)
	_hud.show_route(_route(Vector2i(30, 4)))
	for percent: int in [100, 150]:
		_fixture.options.set_ui_percent(percent)
		for window in WINDOWS:
			get_window().size = window
			await wait_process_frames(3)
			var screen := get_viewport().get_visible_rect()
			var parts := _hud.parts()
			assert_eq(parts.size(), 6)
			for i in parts.size():
				var rect := parts[i].get_global_rect()
				assert_true(screen.encloses(rect), "%s %s in %s at %d %%" % [parts[i].name, rect, screen, percent])
				for j in range(i + 1, parts.size()):
					assert_false(rect.intersects(parts[j].get_global_rect()),
							"%s and %s in %s at %d %%" % [parts[i].name, parts[j].name, screen, percent])


func test_buttons_are_touch_sized() -> void:
	_to_sequential_turns()
	_show(1)
	_hud.show_hero(_play.view(1), 1)
	await wait_process_frames(2)
	assert_gt(UiDriver.buttons(_hud).size(), 6)
	for button: Button in UiDriver.buttons(_hud):
		assert_gte(minf(button.size.x, button.size.y), 52.0, button.text)


func test_shows_the_player_the_day_and_the_stock() -> void:
	var text := UiDriver.text_of(_hud)
	for expected: String in ["Player 1", "Day 1", "Gold", "2000", "Manpower", "50"]:
		assert_string_contains(text, expected)
	_show(2)
	assert_string_contains(UiDriver.text_of(_hud), "Player 2")


func test_stock_counts_with_events() -> void:
	var player := EventPlayer.new()
	_hud.register_animations(player)
	await player.play([ResourceGainedEvent.new(1, &"gold", 500, 5)])
	assert_eq(_hud.shown_amount(&"gold"), 2500)
	await player.play([IncomePaidEvent.new(1, {&"gold": 500, &"food": 10})])
	assert_eq([_hud.shown_amount(&"gold"), _hud.shown_amount(&"food")], [3000, 60])
	await player.play([ResourcesPaidEvent.new(1, {&"gold": 1000}), ResourcesPaidEvent.new(2, {&"gold": 500})])
	assert_eq(_hud.shown_amount(&"gold"), 2000, "only what this player pays")


func test_hero_list_and_panel() -> void:
	watch_signals(_hud)
	_hud.show_hero(_play.view(1), 0)
	assert_false(UiDriver.text_of(_hud).contains("Aurelia"), "nobody is selected")
	await _press("A")
	assert_signal_emitted_with_parameters(_hud, "hero_pressed", [1])
	_play.walk(1, 1, [Vector2i(5, 4)])
	_hud.show_hero(_play.view(1), 1)
	assert_string_contains(UiDriver.text_of(_hud), "Aurelia")
	assert_string_contains(UiDriver.text_of(_hud), "48 / 60")


func test_army_in_the_hud() -> void:
	var hero := _play.view(1).hero(1)
	hero.army.add(&"assassin", 12)
	_hud.show_hero(_play.view(1), 1)
	assert_string_contains(UiDriver.text_of(_hud), "AS\n12")
	_hud.unit_visuals = UnitVisualCatalog.load_default()
	hero.army.add(&"assassin", 5)
	_hud.show_hero(_play.view(1), 1)
	assert_string_contains(UiDriver.text_of(_hud), "17")


## A button to the hero's talents; it calls for the player while there is one to choose.
func test_level_button() -> void:
	watch_signals(_hud)
	var hero := _play.view(1).hero(1)
	_hud.show_hero(_play.view(1), 1)
	await _press("Level 1")
	assert_signal_emit_count(_hud, "level_pressed", 1)
	hero.experience = _rules.hero_growth.thresholds[2]
	_hud.show_hero(_play.view(1), 1)
	await _press("Level up!")
	assert_signal_emit_count(_hud, "level_pressed", 2)
	for id in _rules.talent_ids():
		hero.learn(id)
	_hud.show_hero(_play.view(1), 1)
	assert_not_null(UiDriver.button(_hud, "Level 4"), "nothing is left to learn")


func test_move_button_needs_a_route() -> void:
	watch_signals(_hud)
	_hud.show_hero(_play.view(1), 1)
	assert_true(UiDriver.button(_hud, "Move").disabled)
	_hud.show_route(_route(Vector2i(5, 4)))
	await _press("Move")
	assert_signal_emit_count(_hud, "move_pressed", 1)
	_play.view(1).hero(1).moves = 0
	_hud.show_route(_route(Vector2i(5, 4)))
	assert_true(UiDriver.button(_hud, "Move").disabled, "nothing left to walk today")
	_hud.show_route(null)
	assert_true(UiDriver.button(_hud, "Move").disabled)


func test_vote_only_when_turns_go_one_after_another() -> void:
	assert_null(_hud.vote_button_shown())
	_to_sequential_turns()
	_play.vote(3)
	_show(1)
	var vote := _hud.vote_button_shown()
	assert_string_contains(vote.text, "1 of 3")
	assert_false(vote.button_pressed)
	watch_signals(_hud)
	UiDriver.press(vote)
	await wait_process_frames(1)
	assert_signal_emitted_with_parameters(_hud, "vote_toggled", [true])
	_play.vote(1)
	_show(1)
	assert_true(_hud.vote_button_shown().button_pressed)
	assert_string_contains(_hud.vote_button_shown().text, "2 of 3")


func test_turn_and_menu_buttons() -> void:
	watch_signals(_hud)
	await _press("End turn")
	assert_signal_emit_count(_hud, "end_turn_pressed", 1)
	await _press("Kingdom")
	assert_signal_emit_count(_hud, "kingdom_pressed", 1)
	await _press("Menu")
	await _press("Options")
	assert_signal_emit_count(_hud, "options_pressed", 1)
	await _press("Menu")
	await _press("Leave match")
	assert_signal_emit_count(_hud, "leave_pressed", 1)


func test_busy_disables_the_buttons() -> void:
	_hud.show_hero(_play.view(1), 1)
	_hud.show_route(_route(Vector2i(5, 4)))
	_hud.set_busy(true)
	for text: String in ["End turn", "Move", "Kingdom", "A", "Level 1"]:
		assert_true(UiDriver.button(_hud, text).disabled, text)
	assert_false(UiDriver.button(_hud, "Menu").disabled, "one can always leave")
	_show(1)
	assert_true(UiDriver.button(_hud, "A").disabled, "also when it is drawn anew")
	_hud.set_busy(false)
	for text: String in ["End turn", "Move", "Kingdom", "A", "Level 1"]:
		assert_false(UiDriver.button(_hud, text).disabled, text)


func test_empty_space_lets_taps_through() -> void:
	var behind := _Behind.new()
	add_child_autofree(behind)
	get_window().size = Vector2i(1152, 648)
	await wait_process_frames(2)
	UiDriver.click(get_viewport(), Vector2(576, 300))
	assert_eq(behind.taps, 2, "press and release in the middle")
	UiDriver.click(get_viewport(), _hud.parts()[0].get_global_rect().get_center())
	assert_eq(behind.taps, 2, "a part of the HUD keeps them")


class _Behind:
	extends Node
	var taps := 0

	func _unhandled_input(event: InputEvent) -> void:
		taps += int(event is InputEventMouseButton)


func test_a_tip_stays_until_it_is_dropped() -> void:
	_hud.tip("Gold mine", Vector2(300, 300))
	assert_eq(_hud.tip_text(), "Gold mine")
	_hud.hide_tip()
	assert_eq(_hud.tip_text(), "")


func test_a_portrait_replaces_the_initial() -> void:
	var visual := HeroVisualDef.new()
	visual.hero_id = &"aurelia"
	visual.portrait = ImageTexture.create_from_image(Image.create(64, 64, false, Image.FORMAT_RGBA8))
	_visuals = HeroVisualCatalog.from_defs([visual]).value
	_show(1)
	assert_null(UiDriver.button(_hud, "A"))
	assert_eq(UiDriver.buttons(_hud).filter(func(button: Button) -> bool: return button.icon == visual.portrait).size(), 1)
