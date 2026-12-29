extends GutTest
## Playing one turn on the match screen (docs/ui/match-screen.md §2, §4).

var _rules := AdventureRules.load_default()
var _fixture: OptionsFixture
var _play: MatchScreenDriver


func before_each() -> void:
	_fixture = OptionsFixture.new()
	_fixture.install(get_tree())
	get_window().size = Vector2i(1152, 648)
	_play = MatchScreenDriver.new(self, MatchFixtures.three_homes(_rules), _rules)
	await _play.start_turn()


func after_each() -> void:
	# A function that is still held when the engine shuts down crashes it.
	OrderingWindow.order = Callable()
	_fixture.restore()
	await wait_process_frames(1)


func test_a_turn_starts_at_the_hero() -> void:
	assert_eq(_play.heroes().selected(), 1)
	assert_string_contains(_play.text(), "Aurelia")
	assert_almost_eq(_play.rig().target.focus, BoardCoords.cell_center(Vector2i(2, 4)), Vector3.ONE * 3.0)


func test_tap_twice_to_walk() -> void:
	await _play.tap(Vector2i(5, 4))
	assert_eq(_play.route().count(RouteView.Kind.TARGET), 1)
	assert_string_contains(_play.hud().tip_text(), "Pile of gold")
	assert_string_contains(_play.hud().tip_text(), "Tap again")
	assert_eq(_play.state().hero(1).cell, Vector2i(2, 4), "nothing has happened yet")
	await _play.tap(Vector2i(5, 4))
	await _play.settle()
	assert_eq(_play.state().hero(1).cell, Vector2i(5, 4))
	assert_eq(_play.heroes().view(1).position, BoardCoords.cell_center(Vector2i(5, 4)))
	assert_eq(_play.hud().shown_amount(&"gold"), 2500)
	assert_eq(_play.objects().count(&"pile_gold"), 1, "one of two is left")
	assert_string_contains(_play.text(), "48 / 60")
	assert_eq(_play.route().count(RouteView.Kind.TARGET), 0)


func test_the_move_button_walks_too() -> void:
	await _play.tap(Vector2i(6, 5))
	await _play.press("Move")
	await _play.settle()
	assert_eq(_play.state().hero(1).cell, Vector2i(6, 5))


func test_another_tap_changes_the_target() -> void:
	await _play.tap(Vector2i(6, 5))
	await _play.tap(Vector2i(5, 5))
	assert_eq(_play.state().hero(1).cell, Vector2i(2, 4))
	assert_eq(_play.route().count(RouteView.Kind.TARGET), 1)


func test_tapping_a_mine_goes_to_its_entrance() -> void:
	await _play.go(Vector2i(10, 6))
	assert_eq(_play.state().hero(1).cell, MatchFixtures.MINE_ENTRANCE)
	var flags := _play.screen.get_node("Flags") as OwnerFlagsView
	assert_true(flags.colors().has(MatchFixtures.MINE))


func test_no_way_shows_a_tip() -> void:
	await _play.tap(Vector2i(7, 1))
	assert_string_contains(_play.hud().tip_text(), "No way")
	assert_eq(_play.route().count(RouteView.Kind.TARGET), 0)


func test_tapping_beside_the_map_drops_the_route() -> void:
	await _play.tap(Vector2i(5, 4))
	_play.screen.tapped.emit(CellPicker.NO_CELL, Vector2.ZERO)
	assert_eq(_play.route().count(RouteView.Kind.TARGET), 0)
	assert_eq(_play.hud().tip_text(), "")


func test_warning_before_entering_a_hostile_territory() -> void:
	await _play.tap(Vector2i(17, 4))
	assert_string_contains(_play.hud().tip_text(), "simultaneous turns")


func test_a_guard_opens_the_battle_window() -> void:
	ArmyFixtures.set_army(_play.screen.map.guards[0], [[&"assassin", 12]])
	await _play.tap(Vector2i(13, 1))
	assert_string_contains(_play.hud().tip_text(), "Guard: Assassin x12")
	await _play.tap(Vector2i(13, 1))
	await _play.settle()
	assert_string_contains(UiDriver.text_of(_play.window()), "Assassin x12")
	assert_eq(_play.objects().count(MapMarkerTheme.GUARD), 1, "it stands until the window is closed")
	await _play.press("Close")
	await _play.settle()
	assert_null(_play.window())
	assert_eq(_play.objects().count(MapMarkerTheme.GUARD), 0)
	assert_eq(_play.route().count(RouteView.Kind.TARGET), 0, "nobody wants to go to where the guard was")
	assert_string_contains(_play.text(), "%d / 60" % _play.state().hero(1).moves)
	assert_gt(_play.state().hero(1).moves, 0, "a won fight costs no movement")


func test_one_tap_walks_on_after_a_guard() -> void:
	_play.screen.free()
	_play = MatchScreenDriver.new(self, MatchFixtures.guarded_crossing(_rules), _rules)
	await _play.start_turn()
	await _play.go(Vector2i(9, 5))
	assert_eq(_play.state().living_guards().size(), 1, "one of two is beaten")
	assert_eq(_play.state().index.guards_near(_play.state().hero(1).cell).size(), 1, "stopped beside the guard")
	assert_eq(_play.route().count(RouteView.Kind.TARGET), 1, "the rest of the way is offered again")
	await _play.tap(Vector2i(9, 5))
	await _play.settle()
	assert_eq(_play.state().hero(1).cell, Vector2i(9, 5))


func test_a_chest_opens_its_window() -> void:
	_play.state().beat(MatchFixtures.GUARD)
	_play.state().hero(1).cell = Vector2i(13, 4)
	await _play.tap(Vector2i(14, 1))
	await _play.tap(Vector2i(14, 1))
	await _play.settle()
	assert_string_contains(UiDriver.text_of(_play.window()), "Treasure chest")


func test_reopen_the_window_where_the_hero_stands() -> void:
	await _play.go(Vector2i(3, 6))
	assert_eq(_play.state().hero(1).cell, Vector2i(3, 8), "at the market's door")
	assert_null(_play.window())
	await _play.tap(Vector2i(3, 6))
	assert_string_contains(UiDriver.text_of(_play.window()), "Market")
	_play.window().close()
	await _play.settle()
	await _play.tap(Vector2i(3, 8), 1.0)
	assert_not_null(_play.window(), "tapping the hero does the same")


func test_input_is_ignored_while_busy() -> void:
	_play.heroes().step_seconds = 0.2
	await _play.tap(Vector2i(6, 5))
	await _play.press("Move")
	assert_true(_play.screen.is_busy())
	await _play.tap(Vector2i(6, 7))
	assert_eq(_play.route().count(RouteView.Kind.TARGET), 0)
	_play.hud().end_turn_pressed.emit()
	_play.hud().move_pressed.emit()
	_play.hud().hero_pressed.emit(1)
	assert_eq(_play.screen.adventure.log.size(), 1, "only the walk was ordered")
	await _play.settle()
	assert_eq(_play.state().hero(1).cell, Vector2i(6, 5))


func test_leaving_while_walking_is_safe() -> void:
	_play.heroes().step_seconds = 0.2
	await _play.tap(Vector2i(5, 5))
	await _play.press("Move")
	assert_true(_play.screen.is_busy())
	_play.screen.free()
	await wait_process_frames(5)
	pass_test("no error")


func test_leaving_asks_first() -> void:
	var left: Array[int] = [0]
	_play.screen.leave = func() -> void: left[0] += 1
	await _play.press("Menu")
	await _play.press("Leave match")
	assert_eq(left[0], 0)
	assert_string_contains(UiDriver.text_of(_play.window()), "not saved")
	await _play.press("Cancel")
	assert_eq(left[0], 0)
	await _play.press("Menu")
	await _play.press("Leave match")
	await _play.press("Leave")
	assert_eq(left[0], 1)


## The whole way is wider than the screen from close up.
func test_the_camera_follows_a_walk() -> void:
	# Alone on the map, with the strength to cross it.
	var map := MatchFixtures.three_homes(_rules)
	map.regions[1].start_slot = 0
	map.regions[2].start_slot = 0
	_play.screen.free()
	_play = MatchScreenDriver.new(self, map, _rules)
	await _play.settle()
	_play.state().hero(1).moves = 200
	_play.heroes().step_seconds = 0.1
	await _play.tap(Vector2i(30, 4))
	_play.rig().glide_to(BoardCoords.cell_center(Vector2i(2, 4)), _play.rig().min_distance())
	_play.rig().snap()
	await _play.press("Move")
	var camera := _play.screen.get_node("Camera3D") as Camera3D
	var screen := get_viewport().get_visible_rect()
	var lost := 0
	var frames := 0
	while _play.screen.is_busy():
		frames += 1
		lost += int(not screen.has_point(camera.unproject_position(_play.heroes().view(1).position)))
		await wait_process_frames(1)
	assert_gt(frames, 5)
	assert_eq(lost, 0, "frames without the hero on screen")
	assert_eq(_play.state().hero(1).cell, Vector2i(30, 4))


func test_kingdom_is_a_placeholder() -> void:
	await _play.press("Kingdom")
	assert_string_contains(UiDriver.text_of(_play.window()), "Kingdom")


func test_strategic_look_changes_everything_together() -> void:
	var world := _play.screen.get_node("World") as WorldMapView
	world.look_changed.emit(true)
	assert_eq(_play.route().mark_scale(), RouteView.STRATEGIC_SCALE)
	assert_false(_play.heroes().view(1).figure().visible)
	assert_false((_play.screen.get_node("Flags") as Node3D).visible)
	world.look_changed.emit(false)
	assert_true((_play.screen.get_node("Flags") as Node3D).visible)


func test_player_colours_are_easy_to_tell_apart() -> void:
	var palette := MatchScreen.PALETTE
	assert_gte(palette.colors.size(), 4)
	for i in 4:
		for j in i:
			var a := palette.colors[i]
			var b := palette.colors[j]
			assert_gt(Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length(), 0.5, "players %d and %d" % [j + 1, i + 1])


## At the market, whose window has one button that gives `order`.
func _at_the_ordering_window(order: Callable) -> void:
	_play.screen.free()
	OrderingWindow.order = order
	_play = MatchScreenDriver.new(self, MatchFixtures.three_homes(_rules), _rules, OrderingWindow.screens())
	await _play.start_turn()
	_play.state().hero(1).cell = Vector2i(2, 7)
	await _play.tap(Vector2i(3, 6))
	await _play.tap(Vector2i(3, 6))
	await _play.settle()
	assert_is(_play.window(), OrderingWindow)


static func _sell_metal(context: InteractionContext) -> AdventureOrder:
	return TradeOrder.new(context.player, context.hero_id, context.object_id, &"metals", &"gold", 1)


func test_a_window_gives_an_order() -> void:
	await _at_the_ordering_window(_sell_metal)
	var before := _play.state().player(1).amount(&"gold")
	await _play.press("Order")
	await _play.settle()
	assert_eq(_play.state().player(1).amount(&"metals"), 9)
	assert_gt(_play.state().player(1).amount(&"gold"), before)
	assert_eq([_play.hud().shown_amount(&"metals"), _play.hud().shown_amount(&"gold")],
			[9, _play.state().player(1).amount(&"gold")], "the stock behind the window counts along")
	assert_not_null(_play.window(), "it stays open for the next one")
	await _play.press("Order")
	await _play.settle()
	assert_eq(_play.state().player(1).amount(&"metals"), 8)
	assert_eq(OrderingWindow.results, [true, true] as Array[bool])


## The order is a walk, which takes its time.
func test_a_busy_window_ignores_everything() -> void:
	await _at_the_ordering_window(func(context: InteractionContext) -> AdventureOrder:
		return MoveHeroOrder.new(context.player, context.hero_id, [Vector2i(4, 8), Vector2i(5, 8)]))
	_play.heroes().step_seconds = 0.2
	var orders := _play.screen.adventure.log.size()
	await _play.press("Order")
	var window := _play.window()
	UiDriver.press(UiDriver.button(window, "Order"))
	UiDriver.press(UiDriver.button(window, "Close"))
	UiDriver.escape(get_viewport())
	window.close()
	await wait_process_frames(2)
	assert_eq(_play.window(), window, "still there")
	assert_true(_play.screen.is_busy())
	await _play.settle()
	assert_eq(_play.screen.adventure.log.size(), orders + 1)
	assert_eq(_play.state().hero(1).cell, Vector2i(5, 8))
	await _play.press("Close")
	await _play.settle()
	assert_null(_play.window(), "now it can be closed")
	assert_false(_play.screen.is_busy())


func test_a_refused_order_says_why() -> void:
	await _at_the_ordering_window(func(context: InteractionContext) -> AdventureOrder:
		return TradeOrder.new(context.player, context.hero_id, context.object_id, &"metals", &"gold", 5000))
	await _play.press("Order")
	assert_string_contains(UiDriver.text_of(_play.window()), "Can't pay the cost")
	assert_eq(OrderingWindow.results, [false] as Array[bool])
	OrderingWindow.order = _sell_metal
	await _play.press("Order")
	assert_false(UiDriver.text_of(_play.window()).contains("Can't pay the cost"))


func test_leaving_with_an_open_window_is_safe() -> void:
	await _at_the_ordering_window(func(context: InteractionContext) -> AdventureOrder:
		return MoveHeroOrder.new(context.player, context.hero_id, [Vector2i(4, 8)]))
	_play.heroes().step_seconds = 0.2
	await _play.press("Order")
	_play.screen.free()
	await wait_process_frames(5)
	pass_test("no error")


func test_every_match_has_its_own_seed() -> void:
	var screen: MatchScreen = MatchScreenDriver.SCENE.instantiate()
	screen.setup(MatchFixtures.three_homes(_rules), _rules, 77)
	add_child_autofree(screen)
	assert_eq(screen.adventure.state.seed, 77)
