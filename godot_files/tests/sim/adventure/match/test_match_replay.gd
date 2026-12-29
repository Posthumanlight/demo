extends GutTest
## A match is its first morning plus the log of accepted orders (docs/strategic design/map-turns-and-orders.md §9).

var _rules := SiteFixtures.rules()


## MatchFixtures' map with a camp (id 12) and a market (13) in player 3's land. The guard's and the chest's experience bring
## hero 1 exactly to level 2.
func _start() -> AdventureState:
	var map := MatchFixtures.three_homes_builder(_rules).object(&"mercenary_camp", Vector2i(27, 6)) \
			.object(&"market", Vector2i(30, 6)).build()
	assert_eq(AdventureMapValidator.validate(map, _rules), PackedStringArray())
	var state := MatchFixtures.state_on(map, _rules, 5)
	state.hero(1).experience = 200
	return state


## Three days with a clash, a guard, a vote, simultaneous turns again and every kind of order.
func _played() -> MatchDriver:
	var play := MatchDriver.new(_start())
	play.race_for_the_mine()
	play.end_all([2, 3, 1])
	play.walk(1, 1, [Vector2i(8, 4), Vector2i(11, 1), Vector2i(12, 1)])
	play.vote(1)
	play.end(1)
	play.vote(2)
	play.end(2)
	play.walk(1, 1, [Vector2i(14, 1)])
	play.submit(ChooseOrder.new(1, 1, MatchFixtures.CHEST, 1))
	play.submit(LearnTalentOrder.new(1, 1, TalentOffers.of(play.view(1), play.view(1).hero(1))[0].id))
	play.vote(3)
	play.end_all([1, 2, 3])
	play.walk(3, 3, [Vector2i(28, 5), Vector2i(26, 5), Vector2i(26, 7), Vector2i(27, 7)])
	play.submit(HireOrder.new(3, 3, 12, HireOffers.of(play.view(3), 12)[0].unit_id, 1))
	play.walk(3, 3, [Vector2i(28, 8), Vector2i(30, 8)])
	play.submit(TradeOrder.new(3, 3, 13, &"metals", &"gold", 2))
	play.end_all([3, 1])
	assert_eq(play.refused, PackedStringArray())
	assert_eq([play.adventure.state.day, play.adventure.mode], [3, AdventureMatch.Mode.SIMULTANEOUS])
	assert_eq([play.view(1).hero(1).talents.size(), play.view(3).hero(3).army.stacks.size()], [1, 1])
	return play


func test_replaying_the_log_gives_the_same_match() -> void:
	var play := _played()
	var again := MatchDriver.new(_start())
	for order in play.adventure.log:
		again.submit(order)
	assert_eq(again.refused, PackedStringArray())
	assert_eq(again.adventure.to_dict(), play.adventure.to_dict())


## Whoever clicks in between doesn't matter while turns are simultaneous.
func test_order_of_simultaneous_clicks_does_not_matter() -> void:
	var ways: Dictionary[int, Vector2i] = {1: Vector2i(5, 4), 2: Vector2i(18, 7), 3: Vector2i(30, 4)}
	var results := []
	for order: Array in [[1, 2, 3], [3, 1, 2]]:
		var play := MatchDriver.new(MatchFixtures.state(_rules))
		for player: int in order:
			play.walk(player, player, [ways[player]])
		play.end_all([1, 2, 3])
		results.append(play.adventure.state.to_dict())
	assert_eq(results[0], results[1])


func test_match_survives_json_mid_turn() -> void:
	var play := _played()
	play.walk(2, 2, [Vector2i(21, 7)])
	var data := CodecChecks.json(play.adventure.to_dict())
	var map := play.adventure.state.map
	var read := AdventureMatch.from_dict(data, map, _rules)
	assert_true(read.is_ok(), str(read.errors))
	var restored: AdventureMatch = read.value
	assert_eq(restored.to_dict(), play.adventure.to_dict())
	assert_eq(play.engine.open_players(restored), PackedInt32Array([2]))
	play.engine.submit(restored, EndDayOrder.new(2))
	play.end(2)
	assert_eq(restored.to_dict(), play.adventure.to_dict(), "and goes on in the same way")


func test_wrong_map_or_version_is_refused() -> void:
	var data := MatchDriver.new(MatchFixtures.state(_rules)).adventure.to_dict()
	var other := MatchFixtures.three_homes_builder(_rules).object(&"farm", Vector2i(13, 7)).build()
	assert_eq(AdventureMatch.from_dict(data, other, _rules).errors, PackedStringArray(["the match belongs to another map"]))
	data["v"] = 0
	assert_eq(AdventureMatch.from_dict(data, other, _rules).errors,
			PackedStringArray(["match version 0 is not supported (expected 1)"]))
