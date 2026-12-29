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


## Players 1 and 2 met yesterday: both heroes start the day in B, at these places.
func _start_together(one: Vector2i, two: Vector2i) -> void:
	var state := MatchFixtures.state(_rules)
	state.hero(1).cell = one
	state.hero(2).cell = two
	_play = MatchDriver.new(state)


func _assert_both_rewound(one: Vector2i, two: Vector2i, why: String) -> void:
	assert_eq(_play.refused, PackedStringArray(), "both saw everything succeed")
	_play.end_all([1, 2, 3])
	assert_eq([_play.adventure.mode, _play.adventure.state.day], [Mode.SEQUENTIAL, 1], why)
	assert_eq([_play.adventure.state.hero(1).cell, _play.adventure.state.hero(2).cell], [one, two], why)
	assert_eq((_play.news(1)[0] as TurnsClashedEvent).clash.other(1), 2, why)


func test_stopping_on_the_same_tile_is_a_clash() -> void:
	_start_together(Vector2i(8, 4), Vector2i(15, 7))
	_play.walk(1, 1, [Vector2i(8, 7), Vector2i(9, 8), Vector2i(12, 8)])
	_play.walk(2, 2, [Vector2i(14, 8), Vector2i(12, 8)])
	_assert_both_rewound(Vector2i(8, 4), Vector2i(15, 7), "only one can stand there")


func test_walking_through_the_others_last_tile_is_a_clash() -> void:
	_start_together(Vector2i(8, 4), Vector2i(8, 7))
	_play.walk(1, 1, [Vector2i(8, 6)])
	_play.walk(2, 2, [Vector2i(8, 5), Vector2i(10, 5)])
	_assert_both_rewound(Vector2i(8, 4), Vector2i(8, 7), "player 1 stands in the way in the end")


## The pile is taken before the walk that can't be repeated.
func test_a_clashed_turn_leaves_nothing_behind() -> void:
	_start_together(Vector2i(8, 7), Vector2i(10, 5))
	_play.walk(1, 1, [Vector2i(9, 8)])
	_play.walk(2, 2, [Vector2i(9, 4)])
	_play.walk(2, 2, [Vector2i(9, 8)])
	_assert_both_rewound(Vector2i(8, 7), Vector2i(10, 5), "")
	assert_false(_play.adventure.state.is_taken(MatchFixtures.PILE_B))
	assert_eq(_play.adventure.state.player(2).amount(&"metals"), 10)


## Whoever comes last would own it, so somebody was told something wrong.
func test_visiting_an_own_mine_while_the_other_claims_it_is_a_clash() -> void:
	for owner: int in [1, 2]:
		_start_together(Vector2i(12, 8), Vector2i(9, 5))
		_play.adventure.state.set_owner(MatchFixtures.MINE, owner)
		_play = MatchDriver.new(_play.adventure.state)
		_play.walk(1, 1, [MatchFixtures.MINE_ENTRANCE, Vector2i(12, 6)])
		_play.walk(2, 2, [Vector2i(9, 7), Vector2i(10, 8), MatchFixtures.MINE_ENTRANCE, Vector2i(12, 7)])
		_assert_both_rewound(Vector2i(12, 8), Vector2i(9, 5), "owner %d" % owner)
		assert_eq(_play.adventure.state.owner_of(MatchFixtures.MINE), owner)


func test_sharing_a_territory_peacefully_is_no_clash() -> void:
	_start_together(Vector2i(8, 4), Vector2i(15, 7))
	_play.walk(1, 1, [Vector2i(8, 8)])
	_play.walk(2, 2, [Vector2i(15, 4)])
	_play.end_all([1, 2, 3])
	assert_eq([_play.adventure.mode, _play.adventure.state.day], [Mode.SIMULTANEOUS, 2])


## The promise of simultaneous turns: a day that counts is exactly the day the player saw, whatever the others did. Random walks
## of two heroes who share a territory. (A turn that can't be repeated also reports an error, which fails the test.)
## In the territory there are a mine, a guarded chest, a camp (id 12, door (13, 6)) and a market (13, door (8, 8)).
func test_a_day_that_counts_is_the_day_the_player_saw() -> void:
	var planner := AdventureServices.create_default().planner
	var rng := RandomNumberGenerator.new()
	var clashes := 0
	var used := {}
	var map := MatchFixtures.three_homes_builder(_rules).object(&"mercenary_camp", Vector2i(13, 5)) \
			.object(&"market", Vector2i(8, 6)).build()
	assert_eq(AdventureMapValidator.validate(map, _rules), PackedStringArray())
	var places: Array[Vector2i] = [Vector2i(13, 6), Vector2i(8, 8), Vector2i(14, 1), MatchFixtures.MINE_ENTRANCE]
	for run in 60:
		rng.seed = run
		var start := MatchFixtures.state_on(map, _rules, run)
		start.hero(1).cell = Vector2i(8, 4)
		start.hero(2).cell = Vector2i(15, 7)
		for id: int in [1, 2]:
			start.hero(id).experience = rng.randi_range(0, 2500)
		_play = MatchDriver.new(start)
		var seen: Dictionary[int, AdventureState] = {}
		for player: int in [1, 2]:
			for i in 3:
				var state := _play.view(player)
				var target := Vector2i(rng.randi_range(8, 15), rng.randi_range(3, 8))
				if rng.randf() < 0.5:
					target = places[rng.randi_range(0, places.size() - 1)]
				var way := planner.plan(state, state.hero(player), target)
				if way != null and way.today_steps > 0:
					_play.submit(MoveHeroOrder.new(player, player, way.today()))
				for order in _orders_here(_play.view(player), player, rng):
					if _play.engine.validate(_play.adventure, order).is_ok():
						_play.submit(order)
						used[order.order_type()] = true
			seen[player] = _play.view(player).copy()
		_play.end_all([1, 2, 3])
		if _play.adventure.mode == Mode.SEQUENTIAL:
			clashes += 1
			continue
		var truth := _play.adventure.state
		for player: int in seen:
			var told := "run %d, player %d: hero" % [run, player]
			assert_eq(_without_moves(truth.hero(player)), _without_moves(seen[player].hero(player)), told)
			for stack in HireOffers.of(seen[player], 12):
				if seen[player].hired(12, stack.unit_id) > 0:
					assert_eq(HireOffers.left(truth, 12, stack.unit_id), stack.count, "run %d, player %d: camp" % [run, player])
			assert_eq(truth.owner_of(MatchFixtures.MINE) == player, seen[player].owner_of(MatchFixtures.MINE) == player,
					"run %d, player %d: mine" % [run, player])
			var income := 500 if truth.owner_of(MatchFixtures.MINE) == player else 0
			seen[player].player(player).gain(&"gold", income)
			assert_eq(truth.player(player).to_dict(), seen[player].player(player).to_dict(), "run %d, player %d: stock" % [run, player])
	assert_between(clashes, 5, 55, "both kinds of days are tried")
	assert_eq(used.size(), 4, "every kind of order was given: %s" % [used.keys()])


## Something to do where the hero stands, of each kind that fits, and a talent if one can be learned.
func _orders_here(state: AdventureState, player: int, rng: RandomNumberGenerator) -> Array[AdventureOrder]:
	var out: Array[AdventureOrder] = []
	var hero := state.hero(player)
	for id in state.index.visited_at(hero.cell):
		var def := state.index.object_def(id)
		if def.offer(TradeEffect) != null:
			out.append(TradeOrder.new(player, player, id, &"gold", &"metals", rng.randi_range(1, 3)))
		if def.offer(HireEffect) != null:
			var stack := HireOffers.of(state, id)[rng.randi_range(0, 1)]
			out.append(HireOrder.new(player, player, id, stack.unit_id, rng.randi_range(1, 4)))
		if def.offer(ChoiceEffect) != null:
			out.append(ChooseOrder.new(player, player, id, rng.randi_range(0, 1)))
	for talent in TalentOffers.of(state, hero).slice(0, 1):
		out.append(LearnTalentOrder.new(player, player, talent.id))
	return out


## All that is true of a hero; its movement comes back at the end of the day.
static func _without_moves(hero: AdventureHero) -> Dictionary:
	var out := hero.to_dict()
	out.erase("moves")
	return out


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
