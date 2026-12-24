extends GutTest
## Whose turn it is and how the turns come together (docs/strategic design/map-turns-and-orders.md §1-§3).

const Code := OrderResult.Code
const Mode := AdventureMatch.Mode

var _rules := AdventureRules.load_default()
var _play: MatchDriver


func before_each() -> void:
	_play = MatchDriver.new(MatchFixtures.state(_rules))


func after_each() -> void:
	assert_eq(_play.refused, PackedStringArray(), "every order was accepted")


## An order that must be refused with this code.
func _assert_refused(result: AdventureOrderResult, code: OrderResult.Code, why: String) -> void:
	assert_eq(result.code, code, why)
	_play.refused.clear()


func test_a_match_starts_with_everybody() -> void:
	assert_eq(_play.adventure.mode, Mode.SIMULTANEOUS)
	assert_eq(_play.open(), PackedInt32Array([1, 2, 3]))
	assert_eq(_play.news(1), [])


func test_others_are_invisible_until_all_have_ended() -> void:
	_play.walk(1, 1, [Vector2i(5, 4)])
	assert_true(_play.view(1).is_taken(MatchFixtures.PILE_A), "at once for the player itself")
	assert_eq(_play.view(1).player(1).amount(&"gold"), 2500)
	for state: AdventureState in [_play.view(2), _play.adventure.state]:
		assert_false(state.is_taken(MatchFixtures.PILE_A))
		assert_eq(state.hero(1).cell, Vector2i(2, 4))
	_play.end_all([1, 2])
	assert_eq(_play.open(), PackedInt32Array([3]))
	assert_false(_play.adventure.state.is_taken(MatchFixtures.PILE_A), "one is still playing")
	assert_eq(_play.news(2), [])


func test_day_without_clash() -> void:
	_play.walk(1, 1, [Vector2i(5, 4)])
	_play.walk(3, 3, [Vector2i(30, 4)])
	_play.end_all([3, 1, 2])
	var truth := _play.adventure.state
	assert_eq([truth.day, _play.adventure.mode], [2, Mode.SIMULTANEOUS])
	assert_eq(_play.open(), PackedInt32Array([1, 2, 3]))
	assert_eq([truth.is_taken(MatchFixtures.PILE_A), truth.is_taken(MatchFixtures.PILE_D)], [true, true])
	assert_eq([1, 2, 3].map(func(id: int) -> int: return truth.player(id).amount(&"gold")), [2500, 2000, 2500])
	assert_eq(truth.sorted_heroes().map(func(hero: AdventureHero) -> int: return hero.moves), [60, 60, 60])
	assert_eq(_play.view(2).to_dict(), truth.to_dict(), "everybody sees the new morning")


func test_news_are_what_the_others_did() -> void:
	_play.walk(1, 1, [Vector2i(5, 4)])
	_play.walk(3, 3, [Vector2i(30, 4)])
	_play.end_all([1, 2, 3])
	assert_eq(_play.news_types(2), [HeroMovedEvent.TYPE, ObjectTakenEvent.TYPE, HeroMovedEvent.TYPE, ObjectTakenEvent.TYPE,
			DayStartedEvent.TYPE], "but not how rich they got")
	assert_eq(_play.news(2), [], "only once")
	var own := _play.news(1)
	assert_eq((own[0] as HeroMovedEvent).hero_id, 3, "nothing about oneself")
	assert_eq((own[-1] as DayStartedEvent).day, 2)


func test_income_comes_with_the_new_day() -> void:
	_play.walk(1, 1, [Vector2i(7, 4), Vector2i(10, 7), Vector2i(11, 7)])
	_play.end_all([1, 2, 3])
	assert_eq(_play.adventure.state.player(1).amount(&"gold"), 2000 + 500 + 500, "the pile on the way and the mine")
	assert_eq(_play.news_types(1), [IncomePaidEvent.TYPE, DayStartedEvent.TYPE])
	assert_eq(_play.news_types(2), [HeroMovedEvent.TYPE, ObjectTakenEvent.TYPE, HeroMovedEvent.TYPE, SiteClaimedEvent.TYPE,
			DayStartedEvent.TYPE], "nobody else hears of the income")


func test_same_mine_rewinds_both() -> void:
	_play.race_for_the_mine()
	assert_eq([_play.view(1).owner_of(MatchFixtures.MINE), _play.view(2).owner_of(MatchFixtures.MINE)], [1, 2],
			"both saw it succeed")
	_play.end_all([1, 2, 3])
	var truth := _play.adventure.state
	assert_eq(_play.adventure.mode, Mode.SEQUENTIAL)
	assert_eq([truth.day, truth.owner_of(MatchFixtures.MINE)], [1, 0])
	assert_eq(truth.sorted_heroes().map(func(hero: AdventureHero) -> Array: return [hero.cell, hero.moves]),
			[[Vector2i(2, 4), 60], [Vector2i(20, 7), 60], [Vector2i(30, 4), 52]])
	assert_eq([1, 2, 3].map(func(id: int) -> int: return truth.player(id).amount(&"gold")), [2000, 2000, 2500],
			"only the third player's day counts")
	assert_eq(_play.open(), PackedInt32Array([1]))


func test_the_clashed_play_the_day_again_one_after_another() -> void:
	_play.race_for_the_mine()
	_play.end_all([1, 2, 3])
	_play.walk(1, 1, [Vector2i(7, 4), Vector2i(10, 7), Vector2i(11, 7)])
	assert_eq(_play.adventure.state.owner_of(MatchFixtures.MINE), 0, "not before the turn has ended")
	_play.end(1)
	assert_eq(_play.adventure.state.owner_of(MatchFixtures.MINE), 1)
	assert_eq([_play.open(), _play.adventure.state.day], [PackedInt32Array([2]), 1])
	var met := _play.walk(2, 2, [Vector2i(12, 7)])
	assert_eq(met.events.back().event_type(), HeroesMetEvent.TYPE)
	assert_eq(_play.view(2).hero(2).cell, Vector2i(15, 7), "stopped at the border of the mine's territory")
	_play.end(2)
	assert_eq([_play.adventure.state.day, _play.open()], [2, PackedInt32Array([1])], "the third has already played day 1")
	_play.end(1)
	assert_eq(_play.open(), PackedInt32Array([2]))
	_play.end_all([2, 3])
	assert_eq([_play.adventure.state.day, _play.adventure.mode], [3, Mode.SEQUENTIAL], "it stays like this")


func test_news_of_a_clash() -> void:
	_play.race_for_the_mine()
	_play.end_all([1, 2, 3])
	var news := _play.news(1)
	assert_eq(news.map(func(event: AdventureEvent) -> StringName: return event.event_type()),
			[TurnsClashedEvent.TYPE, TurnModeChangedEvent.TYPE, HeroMovedEvent.TYPE, ObjectTakenEvent.TYPE])
	var clash := (news[0] as TurnsClashedEvent).clash
	assert_eq([clash.a, clash.b, clash.kind, clash.id], [1, 2, TurnClash.Kind.USED, MatchFixtures.MINE])
	assert_eq(clash.other(1), 2)
	assert_eq(_play.news_types(3), [TurnModeChangedEvent.TYPE], "the others don't learn about whom or what")


func test_clash_does_not_depend_on_who_ends_first() -> void:
	var results := []
	for order: Array in [[1, 2, 3], [1, 3, 2], [2, 1, 3], [2, 3, 1], [3, 1, 2], [3, 2, 1]]:
		var play := MatchDriver.new(MatchFixtures.state(_rules))
		play.race_for_the_mine()
		play.end_all(order)
		var data := play.adventure.to_dict()
		data.erase("log")
		results.append(JSON.stringify(data))
	for result: String in results:
		assert_eq(result, results[0])


func test_clash_chain_rewinds_everyone_in_it() -> void:
	var state := MatchFixtures.state(_rules)
	state.add_player(AdventurePlayer.create(4, {}))
	state.add_hero(4, _rules.hero(&"leontius"), Vector2i(4, 8))
	_play = MatchDriver.new(state)
	_play.walk(1, 1, [Vector2i(8, 4)])
	_play.walk(2, 2, [Vector2i(15, 7)])
	_play.walk(3, 3, [Vector2i(25, 4)])
	_play.walk(4, 4, [Vector2i(5, 8)])
	_play.end_all([1, 2, 3, 4])
	assert_eq(_play.adventure.state.sorted_heroes().map(func(hero: AdventureHero) -> Vector2i: return hero.cell),
			[Vector2i(2, 4), Vector2i(20, 7), Vector2i(28, 4), Vector2i(5, 8)])
	assert_eq(_play.adventure.groups, [PackedInt32Array([1]), PackedInt32Array([2]), PackedInt32Array([3])] as Array[PackedInt32Array])
	assert_eq((_play.news(2)[0] as TurnsClashedEvent).clash.other(2), 1)


func test_vote_needs_everybody() -> void:
	_play.race_for_the_mine()
	_assert_refused(_play.vote(1), Code.UNSUPPORTED_ORDER, "turns are simultaneous already")
	_play.end_all([1, 2, 3])
	_play.end_all([1, 2])
	assert_eq(_play.adventure.state.day, 2)
	_play.vote(1)
	_play.vote(3)
	assert_eq(_play.adventure.voters(), PackedInt32Array([1, 3]))
	_play.end_all([1, 2, 3])
	assert_eq(_play.adventure.mode, Mode.SEQUENTIAL, "two of three")
	_play.vote(2)
	_play.vote(3, false)
	_play.end_all([1, 2, 3])
	assert_eq(_play.adventure.mode, Mode.SEQUENTIAL, "one took the vote back")
	_play.vote(3)
	assert_eq(_play.adventure.mode, Mode.SEQUENTIAL, "not before the next day")
	_play.news(1)
	_play.end_all([1, 2, 3])
	assert_eq([_play.adventure.mode, _play.adventure.state.day], [Mode.SIMULTANEOUS, 5])
	assert_eq(_play.adventure.voters(), PackedInt32Array())
	assert_eq(_play.open(), PackedInt32Array([1, 2, 3]))
	assert_eq(_play.news_types(1), [TurnModeChangedEvent.TYPE, DayStartedEvent.TYPE])


func test_orders_out_of_turn() -> void:
	_play.end(1)
	_assert_refused(_play.walk(1, 1, [Vector2i(3, 4)]), Code.NOT_YOUR_TURN, "after ending the turn")
	_assert_refused(_play.end(1), Code.NOT_YOUR_TURN, "ending twice")
	_assert_refused(_play.end(9), Code.NOT_YOUR_TURN, "nobody we know")
	_play = MatchDriver.new(MatchFixtures.state(_rules))
	_play.race_for_the_mine()
	_play.end_all([1, 2, 3])
	_assert_refused(_play.walk(2, 2, [Vector2i(19, 7)]), Code.NOT_YOUR_TURN, "player 1 comes first")


func test_a_refused_order_changes_nothing() -> void:
	var before := _play.adventure.to_dict()
	_assert_refused(_play.walk(1, 1, [Vector2i(7, 4), Vector2i(20, 4)]), Code.BLOCKED, "through the city")
	assert_eq(_play.adventure.to_dict(), before)


func test_single_player_day_follows_day() -> void:
	var map := MatchFixtures.three_homes(_rules)
	map.regions[1].start_slot = 0
	map.regions[2].start_slot = 0
	_play = MatchDriver.new(MatchFixtures.state_on(map, _rules))
	for day in range(1, 4):
		assert_eq([_play.adventure.state.day, _play.open()], [day, PackedInt32Array([1])])
		_play.walk(1, 1, [Vector2i(2 + day, 4)])
		_play.end(1)
	assert_eq(_play.adventure.state.hero(1).cell, Vector2i(5, 4))
