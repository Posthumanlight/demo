extends GutTest
## The mercenary camp's window in a match (docs/ui/match-screen.md §5). The camp has 19 weak (80 gold each) and 6 strong units (260),
## the player 2000 gold.

var _rules := SiteFixtures.rules({"weak": 8, "strong": 26})
var _fixture: OptionsFixture
var _play: MatchScreenDriver


func before_each() -> void:
	_fixture = OptionsFixture.new()
	_fixture.install(get_tree())
	get_window().size = Vector2i(1152, 648)
	await _start(_rules)
	await _play.visit(SiteFixtures.CAMP)


func after_each() -> void:
	_fixture.restore()
	await wait_process_frames(1)


func _start(rules: AdventureRules) -> void:
	if _play != null and is_instance_valid(_play.screen):
		_play.screen.free()
	_play = MatchScreenDriver.new(self, SiteFixtures.map_with_camp(rules), rules)
	await _play.start_turn()


func _text() -> String:
	return UiDriver.text_of(_play.window())


## The row of a unit type.
func _picker(unit: StringName) -> AmountPicker:
	return (_play.window() as HireScreen).picker(unit)


func _press(unit: StringName, button_text: String) -> void:
	UiDriver.press(UiDriver.button(_picker(unit), button_text))
	await wait_process_frames(2)


func _army() -> Array:
	return _play.state().hero(1).army.stacks.map(func(stack: ArmyStack) -> Array: return [stack.unit_id, stack.count])


func test_shows_what_is_left_and_the_days() -> void:
	assert_is(_play.window(), HireScreen)
	for expected: String in ["Weak", "19 left, 80 gold each", "Strong", "6 left, 260 gold each", "New offer in 7 days",
			"0 of 2000 gold"]:
		assert_string_contains(_text(), expected)
	assert_true(UiDriver.button(_play.window(), "Hire").disabled)


func test_two_rows_share_the_purse() -> void:
	await _press(&"strong", "Max")
	assert_eq(_picker(&"strong").value, 6, "1560 gold")
	await _press(&"weak", "Max")
	assert_eq(_picker(&"weak").value, 5, "for the other 440")
	assert_string_contains(_text(), "1960 of 2000 gold")
	await _press(&"strong", "-")
	await _press(&"weak", "Max")
	assert_eq(_picker(&"weak").value, 8, "for 700")


func test_hiring_both() -> void:
	await _press(&"strong", "+")
	await _press(&"weak", "+")
	await _press(&"weak", "+")
	await _play.press("Hire")
	await _play.settle()
	assert_eq(_army().size(), 2)
	assert_has(_army(), [&"strong", 1])
	assert_has(_army(), [&"weak", 2])
	assert_eq(_play.screen.adventure.log.filter(func(order: AdventureOrder) -> bool: return order is HireOrder).size(), 2)
	assert_eq([_play.state().player(1).amount(&"gold"), _play.hud().shown_amount(&"gold")], [1580, 1580])
	for expected: String in ["17 left", "5 left", "0 of 1580 gold", "ST\n1", "WE\n2"]:
		assert_string_contains(_text(), expected)
	assert_string_contains(UiDriver.text_of(_play.hud()), "WE\n2", "also in the HUD")


func test_hired_out() -> void:
	await _press(&"strong", "Max")
	await _play.press("Hire")
	await _play.settle()
	assert_string_contains(_text(), "Hired out")
	assert_true(UiDriver.button(_picker(&"strong"), "Max").disabled)
	assert_false(UiDriver.button(_picker(&"weak"), "Max").disabled)


func test_the_last_day_of_a_week() -> void:
	await _play.press("Close")
	await _play.settle()
	_play.state().day = 7
	await _play.visit(SiteFixtures.CAMP)
	assert_string_contains(_text(), "New offer tomorrow")


## Nine unit types: two on offer, others in the army.
func test_a_full_army() -> void:
	var powers := {}
	for i in 9:
		powers["unit_%d" % i] = 20
	await _start(SiteFixtures.rules(powers))
	var state := _play.state()
	var offered := HireOffers.of(state, SiteFixtures.CAMP).map(func(stack: ArmyStack) -> StringName: return stack.unit_id)
	var others := powers.keys().map(func(id: String) -> StringName: return StringName(id)).filter(
			func(id: StringName) -> bool: return not offered.has(id))
	for id: StringName in others.slice(0, 6):
		state.hero(1).army.add(id, 1)
	await _play.visit(SiteFixtures.CAMP)
	assert_false(_text().contains("No room"), "one place is free")
	await _press(offered[0], "+")
	assert_string_contains(_text(), "No room in the army")
	assert_true(UiDriver.button(_picker(offered[1]), "+").disabled, "it is taken by the first")
	assert_false(UiDriver.button(_picker(offered[0]), "+").disabled)
	await _press(offered[0], "-")
	assert_false(_text().contains("No room"))
	await _play.press("Close")
	await _play.settle()
	state.hero(1).army.add(others[6], 1)
	await _play.visit(SiteFixtures.CAMP)
	for id: StringName in offered:
		assert_true(UiDriver.button(_picker(id), "Max").disabled)
	assert_true(UiDriver.button(_play.window(), "Hire").disabled)


func test_discount_is_shown() -> void:
	await _play.press("Close")
	await _play.settle()
	_play.state().hero(1).learn(&"lead_1")
	await _play.visit(SiteFixtures.CAMP)
	assert_string_contains(_text(), "72 gold each")
	assert_string_contains(_text(), "234 gold each")
