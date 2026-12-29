extends GutTest
## Windows in which one thing of several is taken (docs/ui/match-screen.md §5): a chest and a level-up, played on the match screen.
## Levels and talents are TalentFixtures'.

const CHEST_TILE := Vector2i(14, 1)

var _rules := SiteFixtures.rules()
var _fixture: OptionsFixture
var _play: MatchScreenDriver


func before_each() -> void:
	_fixture = OptionsFixture.new()
	_fixture.install(get_tree())
	get_window().size = Vector2i(1152, 648)
	_play = MatchScreenDriver.new(self, MatchFixtures.three_homes(_rules), _rules)
	await _play.start_turn()


func after_each() -> void:
	_fixture.restore()
	await wait_process_frames(1)


func _hero() -> AdventureHero:
	return _play.state().hero(1)


func _text() -> String:
	return UiDriver.text_of(_play.window())


func _open_chest() -> void:
	_play.state().beat(MatchFixtures.GUARD)
	await _play.visit(MatchFixtures.CHEST)


## Presses the button of the card with this title, once the player has had time to see it.
func _take(title: String) -> void:
	await wait_seconds(ChoiceScreen.SETTLE_SECONDS + 0.05)
	for card: ChoiceCard in _play.window().find_children("*", "ChoiceCard", true, false):
		if UiDriver.text_of(card).contains(title):
			UiDriver.press(UiDriver.buttons(card)[0])
			await _play.settle()
			return
	fail_test("no card '%s'" % title)


## Titles of the talents on offer in the window.
func _offered() -> Array:
	return TalentOffers.of(_play.state(), _hero()).map(func(talent: TalentDef) -> String: return talent.display_name)


func test_gold_from_a_chest() -> void:
	await _open_chest()
	assert_is(_play.window(), ChestScreen)
	assert_string_contains(_text(), "1000 gold")
	assert_string_contains(_text(), "500 experience")
	var buttons := UiDriver.buttons(_play.window()).filter(func(button: Button) -> bool: return button.text == "Take")
	assert_eq(buttons[0].global_position.y, buttons[1].global_position.y, "in one line, though one title needs two")
	await _take("1000 gold")
	assert_null(_play.window())
	assert_false(_play.screen.is_busy())
	assert_eq([_play.state().player(1).amount(&"gold"), _play.hud().shown_amount(&"gold")], [3000, 3000])
	assert_eq(_play.objects().count(&"treasure_chest"), 0)


func test_later_leaves_the_chest() -> void:
	await _open_chest()
	await _play.press("Later")
	await _play.settle()
	assert_null(_play.window())
	assert_eq(_play.objects().count(&"treasure_chest"), 1)
	await _play.tap(CHEST_TILE)
	assert_is(_play.window(), ChestScreen, "it can be opened again")


func test_experience_from_a_chest_can_level_up() -> void:
	_hero().experience = TalentFixtures.THRESHOLDS[0] - 1
	await _open_chest()
	await _take("500 experience")
	assert_is(_play.window(), TalentScreen)
	assert_eq(_play.windows().size(), 1, "never two at once")
	assert_string_contains(_text(), "level 2")
	assert_eq(_play.objects().count(&"treasure_chest"), 0)
	var talent: String = _offered()[1]
	await _take(talent)
	assert_null(_play.window())
	assert_false(_play.screen.is_busy())
	assert_eq(_hero().talents.size(), 1)
	assert_eq(_rules.talent(_hero().talents[0]).display_name, talent)
	assert_not_null(UiDriver.button(_play.hud(), "Level 2"))


func test_choices_follow_each_other() -> void:
	TalentFixtures.teach(_hero(), [&"ride_1", &"haggle_1"], 2)
	await _play.hero_changed()
	await _play.press("Level up!")
	for expected: String in ["Build on what you know", "Learn something new", "Known: Ride 1, Haggle 1"]:
		assert_string_contains(_text(), expected)
	var first := _offered()
	assert_eq(first.size(), 4)
	await _take(first[0])
	assert_is(_play.window(), TalentScreen, "the next choice")
	assert_string_contains(_text(), "Known: Ride 1, Haggle 1, %s" % first[0])
	for title: String in _offered():
		assert_string_contains(_text(), title)
	await _take(_offered()[0])
	assert_null(_play.window())
	assert_eq([_hero().talents.size(), _hero().open_choices()], [4, 0])


## The next offer appears where the last one was; the second tap was not meant for it.
func test_a_double_tap_learns_one_talent() -> void:
	TalentFixtures.teach(_hero(), [], 2)
	await _play.hero_changed()
	await _play.press("Level up!")
	await wait_seconds(ChoiceScreen.SETTLE_SECONDS + 0.05)
	var at := UiDriver.button(_play.window(), "Learn").get_global_rect().get_center()
	UiDriver.click(get_viewport(), at)
	assert_eq(_hero().talents.size(), 1)
	await wait_process_frames(2)
	UiDriver.click(get_viewport(), at)
	await wait_process_frames(2)
	assert_eq(_hero().talents.size(), 1, "nobody has seen the new offer yet")
	await wait_seconds(ChoiceScreen.SETTLE_SECONDS + 0.05)
	UiDriver.click(get_viewport(), at)
	assert_eq(_hero().talents.size(), 2, "but then it can be taken")


## The guard beside the chest brings a level, and the chest's experience the next one.
func test_later_is_later_also_after_two_levels() -> void:
	var content := SiteFixtures.content()
	content.hero_growth = TalentFixtures.growth([1000, 1400])
	var rules: AdventureRules = AdventureRules.create(content).value
	_play.screen.free()
	_play = MatchScreenDriver.new(self, MatchFixtures.three_homes(rules), rules)
	await _play.start_turn()
	_hero().experience = 800
	_hero().cell = Vector2i(15, 2)
	await _play.tap(CHEST_TILE)
	await _play.tap(CHEST_TILE)
	await _play.settle()
	await _play.press("Close")
	await _play.settle()
	assert_is(_play.window(), ChestScreen)
	await _take("500 experience")
	assert_eq(_hero().level(), 3)
	assert_is(_play.window(), TalentScreen)
	assert_eq(_play.windows().size(), 1)
	await _play.press("Later")
	await _play.settle()
	assert_null(_play.window(), "it doesn't ask again")
	assert_false(_play.screen.is_busy())
	assert_eq(_hero().open_choices(), 2, "both still wait")


func test_later_keeps_the_level_up() -> void:
	TalentFixtures.teach(_hero(), [], 1)
	await _play.hero_changed()
	await _play.press("Level up!")
	var offered := _offered()
	await _play.press("Later")
	await _play.settle()
	assert_null(_play.window())
	await _play.press("Level up!")
	for title: String in offered:
		assert_string_contains(_text(), title)


func test_talents_can_be_looked_at_any_time() -> void:
	await _play.press("Level 1")
	assert_string_contains(_text(), "Known: none")
	assert_null(UiDriver.button(_play.window(), "Later"), "there is nothing to put off")
	await _play.press("Close")
	await _play.settle()
	assert_null(_play.window())
	assert_false(_play.screen.is_busy())


## The guard is worth 300; the talents come when the walk and its windows are over.
func test_level_up_after_a_guard() -> void:
	_hero().experience = 800
	await _play.tap(Vector2i(13, 1))
	await _play.tap(Vector2i(13, 1))
	await _play.settle()
	assert_string_contains(_text(), "Battle")
	await _play.press("Close")
	await _play.settle()
	assert_is(_play.window(), TalentScreen)
	assert_eq(_play.objects().count(MapMarkerTheme.GUARD), 0)
	await _play.press("Later")
	await _play.settle()
	assert_false(_play.screen.is_busy())
	assert_not_null(UiDriver.button(_play.hud(), "Level up!"))


func test_the_offer_survives_the_night() -> void:
	# Of a day only the orders are kept, so the true hero must have the experience too.
	for state: AdventureState in [_play.state(), _play.screen.adventure.state]:
		TalentFixtures.teach(state.hero(1), [], 1)
	var offered := _offered()
	for player in 3:
		await _play.end_turn()
		await _play.start_turn()
	assert_eq(_play.state().day, 2)
	await _play.press("Level up!")
	for title: String in offered:
		assert_string_contains(_text(), title)
