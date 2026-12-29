extends GutTest
## What the match screen says in words (docs/ui/match-screen.md §2, §5).

var _rules := AdventureRules.load_default()
var _state: AdventureState


func before_each() -> void:
	_state = MatchFixtures.state(_rules)


func test_a_guard_is_called_by_its_units() -> void:
	ArmyFixtures.set_army(_state.map.guards[0], [[&"assassin", 12], [&"magi_noviate", 5]])
	assert_eq(MatchText.place(_state, Vector2i(13, 1)), "Guard: Assassin x12, Magi Noviate x5")
	_state.beat(MatchFixtures.GUARD)
	assert_eq(MatchText.place(_state, Vector2i(13, 1)), "Grass", "it is gone")


## On the way to a guard there can be another one, on the same day.
func test_a_fight_before_the_target_is_mentioned() -> void:
	_state = MatchFixtures.state_on(MatchFixtures.guarded_crossing(_rules), _rules)
	var planner := RoutePlanner.new(ContactRules.create_default())
	for expected: Array in [[Vector2i(13, 1), true, "past the crossing's guard to the chest's"],
			[Vector2i(7, 4), false, "the crossing's guard itself"], [Vector2i(9, 5), true, "through the crossing"]]:
		var way := planner.plan(_state, _state.hero(1), expected[0])
		var text := MatchText.route(way, _state, expected[0], AdventureMatch.Mode.SIMULTANEOUS)
		assert_eq(text.contains("There is a fight on the way."), expected[1], expected[2])


func test_every_kind_of_clash_has_its_words() -> void:
	for expected: Array in [
		[TurnClash.Kind.USED, MatchFixtures.MINE, "Gold mine"],
		[TurnClash.Kind.USED, MatchFixtures.GUARD, "the guard"],
		[TurnClash.Kind.TERRITORY, 1, "Middle"],
		[TurnClash.Kind.ORDER, 0, "in each other's way"],
	]:
		var clash := TurnClash.create(1, 3, expected[0], expected[1])
		assert_string_contains(MatchText.clash(clash, 1, _state), expected[2])
		assert_string_contains(MatchText.clash(clash, 1, _state), "player 3")
		assert_string_contains(MatchText.clash(clash, 3, _state), "player 1")
