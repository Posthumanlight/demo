extends GutTest
## The market's window in a match (docs/ui/match-screen.md §5), with the values of SiteFixtures: the player has 2000 gold, 10 metals,
## 10 materials and 50 food.

var _rules := SiteFixtures.rules()
var _fixture: OptionsFixture
var _play: MatchScreenDriver


func before_each() -> void:
	_fixture = OptionsFixture.new()
	_fixture.install(get_tree())
	get_window().size = Vector2i(1152, 648)
	_play = MatchScreenDriver.new(self, MatchFixtures.three_homes(_rules), _rules)
	await _play.start_turn()
	await _play.visit(MatchFixtures.MARKET)


func after_each() -> void:
	_fixture.restore()
	await wait_process_frames(1)


func _text() -> String:
	return UiDriver.text_of(_play.window())


func _is_on(button_text: String) -> bool:
	return not UiDriver.button(_play.window(), button_text).disabled


func _stock(resource: StringName) -> int:
	return _play.state().player(1).amount(resource)


func test_rate_and_result() -> void:
	assert_is(_play.window(), MarketScreen)
	assert_string_contains(_text(), "200 gold for 1 metals")
	assert_false(_is_on("Trade"), "nothing is chosen yet")
	for i in 5:
		await _play.press("+")
	assert_string_contains(_text(), "You give 1000 gold and get 5 metals.")
	assert_true(_is_on("Trade"))


func test_max() -> void:
	await _play.press("Max")
	assert_string_contains(_text(), "You give 2000 gold and get 10 metals.")


func test_other_resources() -> void:
	await _play.press("Food  50")
	assert_string_contains(_text(), "8 food for 1 metals")
	await _play.press("Materials")
	assert_string_contains(_text(), "8 food for 1 materials")
	assert_null(UiDriver.button(_play.window(), "Manpower"), "not traded")


func test_the_same_resource_on_both_sides_is_impossible() -> void:
	await _play.press("Gold")
	assert_string_contains(_text(), "1 metals for 50 gold", "what was given is wanted now")
	await _play.press("Gold  2000")
	assert_string_contains(_text(), "200 gold for 1 metals", "and back")


func test_trading_updates_everything() -> void:
	for i in 3:
		await _play.press("+")
	await _play.press("Trade")
	await _play.settle()
	assert_eq([_stock(&"gold"), _stock(&"metals")], [1400, 13])
	assert_eq([_play.hud().shown_amount(&"gold"), _play.hud().shown_amount(&"metals")], [1400, 13])
	assert_not_null(UiDriver.button(_play.window(), "Gold  1400"))
	assert_false(_is_on("Trade"), "the next trade starts at nothing")
	await _play.press("Max")
	assert_string_contains(_text(), "You give 1400 gold and get 7 metals.")


func test_nothing_to_give() -> void:
	await _play.press("Max")
	await _play.press("Trade")
	await _play.settle()
	assert_eq(_stock(&"gold"), 0)
	assert_false(_is_on("Trade"))
	assert_false(_is_on("Max"))
	assert_string_contains(_text(), "Too little gold.")
