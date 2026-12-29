extends GutTest
## Heroes walking on the map (docs/strategic design/map-turns-and-orders.md §4).

const Code := OrderResult.Code

var _rules := AdventureRules.load_default()
var _state: AdventureState
var _handler: MoveHeroHandler


func before_each() -> void:
	_state = MatchFixtures.state(_rules)
	_handler = MoveHeroHandler.new(ContactRules.create_default(), null)


func _order(corners: Array[Vector2i], hero := 1, player := 1) -> MoveHeroOrder:
	return MoveHeroOrder.new(player, hero, MatchFixtures.path(corners))


## Applies a valid order and gives its events back.
func _walk(corners: Array[Vector2i], hero := 1) -> Array[AdventureEvent]:
	var order := _order(corners, hero, _state.hero(hero).player)
	var check := _handler.validate(_state, order)
	assert_true(check.is_ok(), check.message)
	return _handler.apply(_state, order)


func _types(events: Array[AdventureEvent]) -> Array:
	return events.map(func(event: AdventureEvent) -> StringName: return event.event_type())


func test_walks_and_pays() -> void:
	var events := _walk([Vector2i(2, 4), Vector2i(5, 4)])
	assert_eq(_state.hero(1).cell, Vector2i(5, 4))
	assert_eq(_state.hero(1).moves, 60 - 3 * 4)
	assert_eq(events.size(), 1)
	var moved := events[0] as HeroMovedEvent
	assert_eq([moved.hero_id, moved.from, moved.path], [1, Vector2i(2, 4),
			[Vector2i(3, 4), Vector2i(4, 4), Vector2i(5, 4)] as Array[Vector2i]])
	_walk([Vector2i(5, 4), Vector2i(6, 5)])
	assert_eq(_state.hero(1).moves, 48 - 6, "a diagonal step")


func test_rejections() -> void:
	_state.add_hero(1, _rules.hero(&"leontius"), Vector2i(4, 4))
	var before := _state.to_dict()
	var there_and_back: Array[Vector2i] = [Vector2i(2, 4), Vector2i(6, 4), Vector2i(2, 4), Vector2i(6, 4), Vector2i(2, 4)]
	for expected: Array in [
		[_order([Vector2i(2, 4), Vector2i(3, 4)], 9), Code.UNKNOWN_HERO, "unknown hero"],
		[_order([Vector2i(2, 4), Vector2i(3, 4)], 1, 2), Code.NOT_YOUR_HERO, "somebody else's hero"],
		[_order([Vector2i(2, 4)]), Code.EMPTY_PATH, "no path"],
		[MoveHeroOrder.new(1, 1, [Vector2i(4, 5)]), Code.NOT_ADJACENT, "a jump"],
		[MoveHeroOrder.new(1, 1, [Vector2i(2, 4)]), Code.NOT_ADJACENT, "standing still"],
		[_order([Vector2i(2, 4), Vector2i(4, 2), Vector2i(7, 2)]), Code.BLOCKED, "into the mountain"],
		[_order([Vector2i(2, 4), Vector2i(2, 3)]), Code.BLOCKED, "into a building"],
		[_order(there_and_back), Code.OVER_BUDGET, "64 of 60 points"],
		[_order([Vector2i(2, 4), Vector2i(4, 4)]), Code.TILE_TAKEN, "onto an own hero"],
	]:
		assert_eq(_handler.validate(_state, expected[0]).code, expected[1], expected[2])
	assert_eq(_state.to_dict(), before)


func test_guard_stops_and_is_beaten() -> void:
	var events := _walk([Vector2i(2, 4), Vector2i(8, 4), Vector2i(11, 1), Vector2i(13, 1)])
	assert_eq(_state.hero(1).cell, Vector2i(12, 1), "the first tile next to the guard")
	assert_eq(_state.hero(1).moves, 60 - 46, "a won fight costs no movement")
	assert_eq(_types(events), [HeroMovedEvent.TYPE, GuardMetEvent.TYPE, GuardBeatenEvent.TYPE, ExperienceGainedEvent.TYPE])
	assert_eq((events[0] as HeroMovedEvent).path.back(), Vector2i(12, 1))
	assert_eq([(events[1] as GuardMetEvent).guard_id, (events[1] as GuardMetEvent).strength], [MatchFixtures.GUARD, 300])
	assert_true(_state.is_beaten(MatchFixtures.GUARD))


func test_walks_on_after_a_fight() -> void:
	_walk([Vector2i(2, 4), Vector2i(8, 4), Vector2i(11, 1), Vector2i(13, 1)])
	assert_eq(_types(_walk([Vector2i(12, 1), Vector2i(14, 1)])), [HeroMovedEvent.TYPE])
	assert_eq([_state.hero(1).cell, _state.hero(1).moves], [Vector2i(14, 1), 60 - 46 - 8])


## A guard right behind the border of a land that somebody else defends.
func test_a_hero_met_beside_a_guard_ends_the_day() -> void:
	_state = MatchFixtures.state_on(MatchFixtures.three_homes_builder(_rules).guard(Vector2i(9, 3), 100).build(), _rules)
	_state.hero(2).cell = MatchFixtures.MINE_ENTRANCE
	var events := _walk([Vector2i(2, 4), Vector2i(10, 4)])
	assert_eq(_types(events), [HeroMovedEvent.TYPE, GuardMetEvent.TYPE, GuardBeatenEvent.TYPE, ExperienceGainedEvent.TYPE,
			HeroesMetEvent.TYPE])
	assert_eq([_state.hero(1).cell, _state.hero(1).moves], [Vector2i(8, 4), 0])


func test_beaten_guard_no_longer_stops() -> void:
	_state.beat(MatchFixtures.GUARD)
	var events := _walk([Vector2i(2, 4), Vector2i(8, 4), Vector2i(11, 1), Vector2i(13, 1)])
	assert_eq(_types(events), [HeroMovedEvent.TYPE])
	assert_eq([_state.hero(1).cell, _state.hero(1).moves], [Vector2i(13, 1), 10])


func test_entering_a_hostile_territory_stops() -> void:
	_state.hero(2).cell = MatchFixtures.MINE_ENTRANCE
	var events := _walk([Vector2i(2, 4), Vector2i(10, 4)])
	assert_eq([_state.hero(1).cell, _state.hero(1).moves], [Vector2i(8, 4), 0])
	assert_eq(_types(events), [HeroMovedEvent.TYPE, HeroesMetEvent.TYPE])
	var met := events[1] as HeroesMetEvent
	assert_eq([met.hero_id, met.other_id, met.territory], [1, 2, 1])
	assert_eq(_state.hero(2).moves, 60, "the other one loses nothing")


func test_moving_inside_a_shared_territory_is_free() -> void:
	_state.hero(1).cell = Vector2i(8, 4)
	_state.hero(2).cell = MatchFixtures.MINE_ENTRANCE
	assert_eq(_types(_walk([Vector2i(8, 4), Vector2i(10, 4)])), [HeroMovedEvent.TYPE])
	assert_eq(_types(_walk([Vector2i(10, 4), Vector2i(7, 4)])), [HeroMovedEvent.TYPE], "leaving is free too")


func test_hostile_hero_blocks_its_tile() -> void:
	_state.hero(1).cell = Vector2i(9, 5)
	_state.hero(2).cell = Vector2i(10, 5)
	assert_eq(_handler.validate(_state, _order([Vector2i(9, 5), Vector2i(11, 5)])).code, Code.BLOCKED)


func test_own_heroes_pass_each_other() -> void:
	_state.add_hero(1, _rules.hero(&"leontius"), Vector2i(4, 4))
	_walk([Vector2i(2, 4), Vector2i(6, 4)])
	assert_eq(_state.hero(1).cell, Vector2i(6, 4))


func test_stops_before_an_own_hero() -> void:
	_state.add_hero(1, _rules.hero(&"leontius"), Vector2i(8, 4))
	_state.hero(2).cell = MatchFixtures.MINE_ENTRANCE
	var events := _walk([Vector2i(2, 4), Vector2i(10, 4)])
	assert_eq([_state.hero(1).cell, _state.hero(1).moves], [Vector2i(7, 4), 0])
	assert_eq((events[0] as HeroMovedEvent).path.back(), Vector2i(7, 4), "the event ends where the hero stands")
	assert_eq(_types(events), [HeroMovedEvent.TYPE, HeroesMetEvent.TYPE], "they met all the same")


## Not even a step is left: the hero stays where it was.
func test_no_free_tile_before_an_own_hero() -> void:
	_state.hero(1).cell = Vector2i(7, 4)
	_state.add_hero(1, _rules.hero(&"leontius"), Vector2i(8, 4))
	_state.hero(2).cell = MatchFixtures.MINE_ENTRANCE
	assert_eq(_types(_walk([Vector2i(7, 4), Vector2i(9, 4)])), [HeroesMetEvent.TYPE])
	assert_eq(_state.hero(1).cell, Vector2i(7, 4))
