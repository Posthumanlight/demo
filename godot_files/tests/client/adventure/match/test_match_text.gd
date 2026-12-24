extends GutTest
## What the match screen says in words (docs/ui/match-screen.md §2, §5).

var _rules := AdventureRules.load_default()
var _state: AdventureState


func before_each() -> void:
	_state = MatchFixtures.state(_rules)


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
