extends GutTest
## What all orders given at a place have in common (docs/strategic design/items-and-map-sites.md §4), shown with trades.

const Code := OrderResult.Code

var _rules := SiteFixtures.rules()
var _state: AdventureState


func before_each() -> void:
	_state = MatchFixtures.state(_rules)
	_state.hero(1).cell = SiteFixtures.MARKET_DOOR


func _code(player: int, hero: int, object: int) -> OrderResult.Code:
	return TradeHandler.new().validate(_state, TradeOrder.new(player, hero, object, &"gold", &"metals", 1)).code


func test_only_an_own_hero() -> void:
	assert_eq(_code(1, 1, MatchFixtures.MARKET), Code.OK)
	assert_eq(_code(1, 9, MatchFixtures.MARKET), Code.UNKNOWN_HERO)
	assert_eq(_code(2, 1, MatchFixtures.MARKET), Code.NOT_YOUR_HERO)


func test_only_where_the_hero_stands() -> void:
	_state.hero(1).cell = SiteFixtures.MARKET_DOOR + Vector2i.RIGHT
	assert_eq(_code(1, 1, MatchFixtures.MARKET), Code.NOT_THERE, "a tile beside the door")
	_state.hero(1).cell = MatchFixtures.MINE_ENTRANCE
	assert_eq(_code(1, 1, MatchFixtures.MINE), Code.NOT_THERE, "a mine doesn't trade")
	assert_eq(_code(1, 1, 99), Code.NOT_THERE, "there is no such thing")


func test_not_when_it_is_gone() -> void:
	_state.take(MatchFixtures.MARKET)
	assert_eq(_code(1, 1, MatchFixtures.MARKET), Code.NOT_THERE)


func test_needs_no_movement() -> void:
	_state.hero(1).moves = 0
	assert_eq(_code(1, 1, MatchFixtures.MARKET), Code.OK)


## Like every order: on the player's own copy at once, on the true map when the turns are brought together.
func test_goes_through_the_engine() -> void:
	var play := MatchDriver.new(MatchFixtures.state(_rules))
	play.walk(1, 1, [Vector2i(2, 7), SiteFixtures.MARKET_DOOR])
	play.submit(TradeOrder.new(1, 1, MatchFixtures.MARKET, &"gold", &"metals", 5))
	assert_eq(play.refused, PackedStringArray())
	assert_eq(play.view(1).player(1).amount(&"metals"), 15)
	assert_eq(play.adventure.state.player(1).amount(&"metals"), 10)
	play.end_all([1, 2, 3])
	assert_eq(play.adventure.state.player(1).amount(&"metals"), 15)
	assert_false(play.news_types(2).has(ResourcesPaidEvent.TYPE), "nobody else learns of it")
