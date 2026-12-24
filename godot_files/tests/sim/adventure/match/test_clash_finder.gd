extends GutTest
## When two players' turns of the same day exclude each other (docs/strategic design/map-turns-and-orders.md §2.3).

var _rules := AdventureRules.load_default()
var _morning: AdventureState
var _handler := MoveHeroHandler.new(ContactRules.create_default(), VisitService.new())


func before_each() -> void:
	_morning = MatchFixtures.state(_rules)


## A player's day: its hero walks along each of these ways, on its own copy of the morning.
func _turn(player: int, ways: Array = []) -> PlayerTurn:
	var turn := PlayerTurn.create(player, _morning.copy())
	var hero := turn.state.heroes_of(player)[0]
	for corners: Array[Vector2i] in ways:
		var order := MoveHeroOrder.new(player, hero.id, MatchFixtures.path(corners))
		assert_true(_handler.validate(turn.state, order).is_ok(), _handler.validate(turn.state, order).message)
		turn.events.append_array(_handler.apply(turn.state, order))
	return turn


func _clashes(turns: Array[PlayerTurn]) -> Array:
	return ClashFinder.find(turns).map(func(clash: TurnClash) -> Array: return [clash.a, clash.b, clash.kind, clash.id])


func _way(corners: Array[Vector2i]) -> Array[Vector2i]:
	return corners


func test_days_apart_do_not_clash() -> void:
	assert_eq(_clashes([_turn(1, [_way([Vector2i(2, 4), Vector2i(5, 4)])]), _turn(2),
			_turn(3, [_way([Vector2i(28, 4), Vector2i(30, 4)])])]), [])


func test_using_the_same_thing() -> void:
	var one := _turn(1, [_way([Vector2i(2, 4), Vector2i(7, 4), Vector2i(10, 7), Vector2i(11, 7)])])
	var two := _turn(2, [_way([Vector2i(20, 7), Vector2i(11, 7)])])
	assert_eq(_clashes([one, two]), [[1, 2, TurnClash.Kind.USED, MatchFixtures.MINE]], "named by the mine, not the land")
	assert_eq(_clashes([two, one]), [[1, 2, TurnClash.Kind.USED, MatchFixtures.MINE]])


func test_entering_and_passing_count() -> void:
	# Player 1 walks into B and out again; player 2 comes to another corner of it.
	var one := _turn(1, [_way([Vector2i(2, 4), Vector2i(8, 4), Vector2i(6, 4)])])
	var two := _turn(2, [_way([Vector2i(20, 7), Vector2i(15, 7)])])
	assert_eq(_clashes([one, two]), [[1, 2, TurnClash.Kind.TERRITORY, 1]])


func test_morning_position_counts() -> void:
	_morning.hero(2).cell = Vector2i(14, 7)
	# Player 2 has left B before player 1 looks at it, but nobody knows what happened first.
	var one := _turn(1, [_way([Vector2i(2, 4), Vector2i(8, 4)])])
	var two := _turn(2, [_way([Vector2i(14, 7), Vector2i(17, 7)])])
	assert_eq(_clashes([one, two]), [[1, 2, TurnClash.Kind.TERRITORY, 1]])
	assert_eq(_clashes([one, _turn(2)]), [[1, 2, TurnClash.Kind.TERRITORY, 1]], "and when it only stands there")


func test_staying_in_a_shared_territory_is_no_clash() -> void:
	_morning.hero(1).cell = Vector2i(8, 4)
	_morning.hero(2).cell = Vector2i(14, 7)
	assert_eq(_clashes([_turn(1, [_way([Vector2i(8, 4), Vector2i(8, 7)])]),
			_turn(2, [_way([Vector2i(14, 7), Vector2i(12, 8)])])]), [])


## The hero never got into the territory (an own hero stands on its first tile), but it met the other one.
func test_meeting_from_outside_counts() -> void:
	_morning.hero(2).cell = Vector2i(14, 7)
	_morning.add_hero(1, _rules.hero(&"leontius"), Vector2i(8, 4))
	_morning.hero(1).cell = Vector2i(6, 4)
	var one := _turn(1, [_way([Vector2i(6, 4), Vector2i(9, 4)])])
	assert_eq(one.state.hero(1).cell, Vector2i(7, 4))
	assert_eq(_clashes([one, _turn(2)]), [[1, 2, TurnClash.Kind.TERRITORY, 1]])


func test_every_pair_is_checked() -> void:
	var turns: Array[PlayerTurn] = [_turn(1), _turn(2), _turn(3)]
	turns[0].events = [SiteClaimedEvent.new(1, 7, 1, 0)] as Array[AdventureEvent]
	turns[1].events = [SiteClaimedEvent.new(2, 7, 2, 0), GuardBeatenEvent.new(2, 11)] as Array[AdventureEvent]
	turns[2].events = [GuardBeatenEvent.new(3, 11)] as Array[AdventureEvent]
	assert_eq(_clashes(turns), [[1, 2, TurnClash.Kind.USED, 7], [2, 3, TurnClash.Kind.USED, 11]])
