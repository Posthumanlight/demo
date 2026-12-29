extends GutTest
## Talents: what a level-up offers and what learning does (docs/strategic design/hero-talents.md), with the talents of
## TalentFixtures.

const Code := OrderResult.Code

var _rules := SiteFixtures.rules()
var _state: AdventureState
var _hero: AdventureHero
var _handler := LearnTalentHandler.new()


func before_each() -> void:
	_state = MatchFixtures.state(_rules)
	_hero = _state.hero(1)


func _ids(state := _state, hero_id := 1) -> Array:
	return TalentOffers.of(state, state.hero(hero_id)).map(func(talent: TalentDef) -> StringName: return talent.id)


## How often each talent is offered in 300 matches.
func _counts(known: Array[StringName]) -> Dictionary:
	TalentFixtures.teach(_hero, known, 1)
	var out := {}
	for match_seed in 300:
		_state.seed = match_seed
		for id: StringName in _ids():
			out[id] = out.get(id, 0) + 1
	return out


func test_no_offer_without_a_choice() -> void:
	assert_eq(_ids(), [])
	TalentFixtures.teach(_hero, [&"ride_1"])
	assert_eq(_ids(), [])


func test_two_deeper_and_two_new() -> void:
	TalentFixtures.teach(_hero, [&"ride_1", &"haggle_1"], 1)
	for match_seed in 40:
		_state.seed = match_seed
		var offer := TalentOffers.of(_state, _hero)
		assert_eq(offer.map(func(talent: TalentDef) -> bool: return talent.requires.is_empty()), [false, false, true, true],
				"those that build on something come first")
		assert_eq(_ids().size(), 4)
		assert_ne(_ids()[0], _ids()[1])
		assert_ne(_ids()[2], _ids()[3])


func test_a_short_group_is_filled_up() -> void:
	var beginner := _counts([])
	assert_eq(beginner.values().reduce(func(a: int, b: int) -> int: return a + b), 1200, "always four, all new")
	assert_eq(beginner.size(), 5)
	before_each()
	TalentFixtures.teach(_hero, [&"ride_1", &"haggle_1", &"lead_1", &"study_1"], 1)
	assert_eq(_ids().slice(3), [&"rest_1"], "only one new one is left, so three build on something")
	assert_eq(_ids().size(), 4)


func test_requirements() -> void:
	var counts := _counts([&"ride_1"])
	assert_has(counts, &"ride_2")
	assert_has(counts, &"gallop")
	for id: StringName in [&"ride_1", &"ride_3", &"haggle_2"]:
		assert_does_not_have(counts, id)


func test_weights() -> void:
	var content := SiteFixtures.content()
	for talent in content.talents:
		talent.weight = 100 if talent.id == &"rest_1" else 1
	_rules = AdventureRules.create(content).value
	before_each()
	assert_gt(_counts([])[&"rest_1"], 290)
	_rules = SiteFixtures.rules()


func test_the_offer_never_changes() -> void:
	TalentFixtures.teach(_hero, [&"ride_1"], 1)
	var play := MatchDriver.new(_state)
	var offer := _ids(play.view(1))
	assert_eq(offer.size(), 4)
	assert_eq(_ids(play.view(1).copy()), offer, "saved and loaded")
	play.race_for_the_mine()
	play.end_all([1, 2, 3])
	assert_eq(play.adventure.mode, AdventureMatch.Mode.SEQUENTIAL)
	assert_eq(_ids(play.view(1)), offer, "the day is played again")
	play.end_all([1, 2])
	assert_eq(play.adventure.state.day, 2)
	assert_eq(_ids(play.view(1)), offer, "the next day")
	play.view(1).hero(1).experience = TalentFixtures.THRESHOLDS[3]
	assert_eq(_ids(play.view(1)), offer, "another level waits behind it")


func test_heroes_and_matches_differ() -> void:
	for id: int in [1, 2]:
		TalentFixtures.teach(_state.hero(id), [], 1)
	var one := []
	var two := []
	for match_seed in 20:
		_state.seed = match_seed
		one.append(_ids(_state, 1))
		two.append(_ids(_state, 2))
	assert_ne(one, two)
	assert_gt(one.reduce(func(seen: Dictionary, offer: Array) -> Dictionary: return seen.merged({offer: true}), {}).size(), 5)


func test_nothing_left_to_learn() -> void:
	TalentFixtures.teach(_hero, _rules.talent_ids(), 1)
	assert_eq(_hero.open_choices(), 1)
	assert_eq(_ids(), [])


func test_learning() -> void:
	TalentFixtures.teach(_hero, [], 1)
	_state.seed = _seed_offering(&"ride_1")
	var order := LearnTalentOrder.new(1, 1, &"ride_1")
	assert_true(_handler.validate(_state, order).is_ok())
	var events := _handler.apply(_state, order)
	assert_eq(events.size(), 1)
	var learned := events[0] as TalentLearnedEvent
	assert_eq([learned.player, learned.hero_id, learned.talent_id], [1, 1, &"ride_1"])
	assert_eq([_hero.talents, _hero.open_choices()], [[&"ride_1"] as Array[StringName], 0])
	assert_eq([_hero.max_moves(), _hero.moves], [66, 60], "more movement counts from the next morning")
	RefillMovementStep.new().run(_state)
	assert_eq(_hero.moves, 66)
	_hero.learn(&"ride_2")
	assert_eq(_hero.max_moves(), 72, "percentages add up")
	_hero.learn(&"gallop")
	assert_eq(_hero.max_moves(), 79, "(60 + 6) x 120 %")


func _seed_offering(id: StringName) -> int:
	for match_seed in 100:
		_state.seed = match_seed
		if _ids().has(id):
			return match_seed
	return -1


func _assert_refused(order: LearnTalentOrder, code: OrderResult.Code) -> void:
	var before := _state.to_dict()
	assert_eq(_handler.validate(_state, order).code, code, str(order.to_dict()))
	assert_eq(_state.to_dict(), before)


func test_only_what_is_offered() -> void:
	_assert_refused(LearnTalentOrder.new(1, 1, &"ride_1"), Code.NOT_ON_OFFER)
	TalentFixtures.teach(_hero, [], 1)
	var offered := _ids()
	for id in _rules.talent_ids():
		if not offered.has(id):
			_assert_refused(LearnTalentOrder.new(1, 1, id), Code.NOT_ON_OFFER)
	_assert_refused(LearnTalentOrder.new(1, 1, &"flying"), Code.NOT_ON_OFFER)
	_assert_refused(LearnTalentOrder.new(2, 1, offered[0]), Code.NOT_YOUR_HERO)
	_assert_refused(LearnTalentOrder.new(1, 7, offered[0]), Code.UNKNOWN_HERO)


func test_better_rates_and_prices() -> void:
	var content := SiteFixtures.content({"weak": 8, "strong": 26})
	content.unit_price_json = "{\"version\": 1, \"gold\": {\"weak\": 81, \"strong\": 1}}"
	_rules = AdventureRules.create(content).value
	_state = SiteFixtures.state_with_camp(_rules)
	_hero = _state.hero(1)
	_hero.learn(&"haggle_1")
	_hero.learn(&"lead_1")
	assert_eq(SiteFixtures.trade(50).percent_for(_hero), 60)
	assert_eq(SiteFixtures.trade(95).percent_for(_hero), 100, "never more than it is worth")
	_hero.cell = SiteFixtures.MARKET_DOOR
	TradeHandler.new().apply(_state, TradeOrder.new(1, 1, MatchFixtures.MARKET, &"gold", &"metals", 1))
	assert_eq(_state.player(1).amount(&"gold"), 2000 - 167)
	assert_eq([HireOffers.price(_rules, _hero, &"weak"), HireOffers.price(_rules, _hero, &"strong")], [73, 1],
			"72.9 and 0.9 rounded up")
	_hero.cell = SiteFixtures.CAMP_DOOR
	HireHandler.new().apply(_state, HireOrder.new(1, 1, SiteFixtures.CAMP, &"weak", 2))
	assert_eq(_state.player(1).amount(&"gold"), 2000 - 167 - 146)
	_rules = SiteFixtures.rules()


func test_a_hero_survives_json() -> void:
	TalentFixtures.teach(_hero, [&"ride_1", &"study_1"], 1)
	_hero.note_visit(MatchFixtures.MARKET)
	var read := _state.copy().hero(1)
	assert_eq(read.to_dict(), _hero.to_dict())
	assert_eq([read.talents, read.experience, read.max_moves(), read.has_visited(MatchFixtures.MARKET), read.has_visited(1)],
			[[&"ride_1", &"study_1"] as Array[StringName], 3200, 66, true, false])
	var data := _state.to_dict()
	data["heroes"][0]["talents"] = ["flying"]
	assert_eq(AdventureState.from_dict(data, _state.index).errors, PackedStringArray(["heroes[0].talents: unknown talent 'flying'"]))


func test_shipped_talents() -> void:
	var shipped := AdventureRules.load_default()
	assert_eq(shipped.talent_ids().size(), 16)
	for skill: String in ["logistics", "commerce", "diplomacy", "learning"]:
		for rank: int in [1, 2, 3]:
			assert_not_null(shipped.talent(StringName("%s_%d" % [skill, rank])), skill)
	for path in ContentIndex.files(AdventureRules.ROOT + "talents"):
		assert_eq(String(load(path).id) + ".tres", path.get_file(), "file name must match the id")
	assert_eq(shipped.hero_growth.level_at(33999), 14)
	assert_eq(shipped.hero_growth.level_at(34000), 15)
	var hero := MatchFixtures.state(shipped).hero(1)
	for id in shipped.talent_ids():
		assert_ne(shipped.talent(id).description, "", id)
		hero.learn(id)
	assert_between(hero.max_moves(), 70, 120)
	assert_lt((shipped.object_def(&"market").offer(TradeEffect) as TradeEffect).percent_for(hero), 100)
	for id in shipped.unit_ids():
		assert_gt(HireOffers.price(shipped, hero, id), 0)
		assert_lt(HireOffers.price(shipped, hero, id), shipped.unit_price(id))
