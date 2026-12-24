extends GutTest
## What happens at the end of a day (docs/strategic design/items-and-map-sites.md §4, heroes.md §3).

var _rules := AdventureRules.load_default()


## Pays the income and gives player -> resource -> amount.
func _income(state: AdventureState) -> Dictionary:
	var out := {}
	for event: IncomePaidEvent in IncomeStep.new().run(state):
		out[event.player] = event.amounts
	return out


func test_income_of_a_mine() -> void:
	var state := MatchFixtures.state(_rules)
	assert_eq(_income(state), {}, "nobody owns anything that pays")
	state.set_owner(MatchFixtures.MINE, 1)
	assert_eq(_income(state), {1: {&"gold": 500}})
	assert_eq([state.player(1).amount(&"gold"), state.player(2).amount(&"gold")], [2500, 2000])


## Id 12 is a storehouse in the mine's territory, 13 a farm there, 14 a storehouse elsewhere.
func test_storehouses_raise_income_of_their_territory() -> void:
	var map := MatchFixtures.three_homes_builder(_rules).object(&"storehouse", Vector2i(13, 5)) \
			.object(&"farm", Vector2i(13, 7)).object(&"storehouse", Vector2i(23, 6)).build()
	assert_eq(AdventureMapValidator.validate(map, _rules), PackedStringArray())
	var state := MatchFixtures.state_on(map, _rules)
	state.set_owner(MatchFixtures.MINE, 1)
	state.set_owner(13, 1)
	state.set_owner(14, 1)
	assert_eq(_income(state), {1: {&"gold": 500, &"food": 10}}, "a storehouse elsewhere doesn't help")
	state.set_owner(12, 2)
	assert_eq(_income(state), {1: {&"gold": 500, &"food": 10}}, "nor somebody else's")
	state.set_owner(12, 1)
	assert_eq(_income(state), {1: {&"gold": 625, &"food": 12}}, "a quarter more, rounded down")


func test_heroes_are_refilled() -> void:
	var state := MatchFixtures.state(_rules)
	state.hero(1).moves = 0
	state.hero(2).moves = 13
	assert_eq(RefillMovementStep.new().run(state), [] as Array[AdventureEvent])
	assert_eq(state.sorted_heroes().map(func(hero: AdventureHero) -> int: return hero.moves), [60, 60, 60])
