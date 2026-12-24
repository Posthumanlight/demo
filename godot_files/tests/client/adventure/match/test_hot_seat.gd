extends GutTest
## Several players on one screen (docs/ui/match-screen.md §5).

var _rules := AdventureRules.load_default()
var _fixture: OptionsFixture
var _play: MatchScreenDriver


func before_each() -> void:
	_fixture = OptionsFixture.new()
	_fixture.install(get_tree())
	get_window().size = Vector2i(1152, 648)
	_play = MatchScreenDriver.new(self, MatchFixtures.three_homes(_rules), _rules)
	await wait_process_frames(2)


func after_each() -> void:
	_fixture.restore()
	await wait_process_frames(1)


func _curtain() -> HandoverPanel:
	return _play.screen.hot_seat.curtain()


func test_curtain_hides_the_map() -> void:
	assert_not_null(_curtain())
	assert_string_contains(UiDriver.text_of(_curtain()), "Player 1")
	assert_true(_curtain().covers(get_viewport().get_visible_rect()))
	await _play.tap(Vector2i(5, 4))
	assert_eq(_play.route().count(RouteView.Kind.TARGET), 0, "nobody plays yet")
	await _play.start_turn()
	assert_null(_curtain())


func test_hot_seat_day() -> void:
	await _play.start_turn()
	await _play.go(Vector2i(5, 4))
	await _play.end_turn()
	assert_string_contains(UiDriver.text_of(_curtain()), "Player 2")
	await _play.start_turn()
	assert_eq(_play.heroes().view(1).position, BoardCoords.cell_center(Vector2i(2, 4)), "player 2 doesn't know yet")
	assert_eq(_play.objects().count(&"pile_gold"), 2)
	assert_eq(_play.hud().shown_amount(&"gold"), 2000)
	await _play.end_turn()
	await _play.start_turn()
	await _play.go(Vector2i(30, 4))
	await _play.end_turn()
	assert_string_contains(UiDriver.text_of(_curtain()), "Player 1")
	assert_string_contains(UiDriver.text_of(_curtain()), "Day 2")
	var walks: Array[int] = []
	_play.heroes().walking.connect(func(hero: int, _from: Vector2i, _to: Vector2i) -> void: walks.append(hero))
	await _play.start_turn()
	assert_eq(walks, [3] as Array[int], "only what the others did is shown")
	assert_eq(_play.heroes().view(3).position, BoardCoords.cell_center(Vector2i(30, 4)))
	assert_eq(_play.objects().count(&"pile_gold"), 0)
	assert_string_contains(_play.text(), "Day 2")
	assert_string_contains(_play.text(), "60 / 60")


func test_income_counts_up_with_the_news() -> void:
	await _play.start_turn()
	await _play.go(Vector2i(10, 6))
	await _play.end_turn()
	for i in 2:
		await _play.start_turn()
		await _play.end_turn()
	await _play.start_turn()
	assert_eq(_play.hud().shown_amount(&"gold"), 3000, "a pile on the way and a day of the mine")


func test_news_can_be_skipped() -> void:
	await _play.start_turn()
	await _play.go(Vector2i(6, 7))
	await _play.end_turn()
	await _play.start_turn()
	await _play.end_turn()
	await _play.start_turn()
	await _play.end_turn()
	await _play.start_turn()
	await _play.end_turn()
	_play.heroes().step_seconds = 5.0
	await _play.press("Start turn")
	assert_true(_play.screen.is_busy(), "player 1 walks")
	UiDriver.click(get_viewport(), Vector2(576, 200))
	await _play.settle()
	assert_false(_play.screen.is_busy())
	assert_eq(_play.heroes().view(1).position, BoardCoords.cell_center(Vector2i(6, 7)))


func test_far_route_is_offered_again_next_day() -> void:
	await _play.start_turn()
	_play.state().hero(1).moves = 20
	await _play.go(Vector2i(15, 6))
	assert_ne(_play.state().hero(1).cell, Vector2i(15, 6))
	assert_gt(_play.route().count(RouteView.Kind.LATER), 0, "the rest stays on the map")
	assert_true(UiDriver.button(_play.screen, "Move").disabled)
	await _play.end_turn()
	await _play.start_turn()
	await _play.end_turn()
	await _play.start_turn()
	await _play.end_turn()
	await _play.start_turn()
	assert_eq(_play.route().count(RouteView.Kind.TARGET), 1)
	assert_false(UiDriver.button(_play.screen, "Move").disabled)


func test_clash_on_screen() -> void:
	await _play.start_turn()
	await _play.go(Vector2i(10, 6))
	await _play.end_turn()
	await _play.start_turn()
	await _play.go(Vector2i(10, 6))
	assert_eq(_play.state().owner_of(MatchFixtures.MINE), 2)
	await _play.end_turn()
	await _play.start_turn()
	await _play.go(Vector2i(30, 4))
	await _play.end_turn()
	var message := UiDriver.text_of(_curtain())
	for expected: String in ["Player 1", "Day 1", "player 2", "Gold mine", "one after another"]:
		assert_string_contains(message, expected)
	await _play.start_turn()
	assert_eq(_play.heroes().view(1).position, BoardCoords.cell_center(Vector2i(2, 4)), "back home")
	assert_eq(_play.heroes().view(3).position, BoardCoords.cell_center(Vector2i(30, 4)), "player 3's day counts")
	assert_eq(_play.hud().shown_amount(&"gold"), 2000)
	assert_false((_play.screen.get_node("Flags") as OwnerFlagsView).colors().has(MatchFixtures.MINE))
	assert_eq(_play.route().count(RouteView.Kind.TARGET), 1, "where it wanted to go is offered again")
	assert_false(UiDriver.button(_play.screen, "Move").disabled)
	assert_not_null(_play.hud().vote_button_shown())
	await _play.press(_play.hud().vote_button_shown().text)
	assert_string_contains(_play.hud().vote_button_shown().text, "1 of 3")
	assert_eq(_play.screen.adventure.voters(), PackedInt32Array([1]))


func test_one_player_needs_no_curtain() -> void:
	var map := MatchFixtures.three_homes(_rules)
	map.regions[1].start_slot = 0
	map.regions[2].start_slot = 0
	_play.screen.free()
	_play = MatchScreenDriver.new(self, map, _rules)
	await _play.settle()
	assert_null(_curtain())
	await _play.end_turn()
	await _play.settle()
	assert_null(_curtain())
	assert_string_contains(_play.text(), "Day 2")
