extends GutTest
## What heroes do at the things on the map (docs/strategic design/items-and-map-sites.md §4).

var _rules := AdventureRules.load_default()
var _state: AdventureState
var _handler: MoveHeroHandler


func before_each() -> void:
	_use(MatchFixtures.three_homes(_rules))


func _use(map: AdventureMapDef) -> void:
	_state = MatchFixtures.state_on(map, _rules)
	_handler = MoveHeroHandler.new(ContactRules.create_default(), VisitService.new())


func _walk(corners: Array[Vector2i], hero := 1) -> Array[AdventureEvent]:
	_state.hero(hero).cell = corners[0]
	_state.hero(hero).moves = 60
	var order := MoveHeroOrder.new(_state.hero(hero).player, hero, MatchFixtures.path(corners))
	var check := _handler.validate(_state, order)
	assert_true(check.is_ok(), check.message)
	return _handler.apply(_state, order)


func _types(events: Array[AdventureEvent]) -> Array:
	return events.map(func(event: AdventureEvent) -> StringName: return event.event_type())


func _screens(events: Array[AdventureEvent]) -> Array:
	return events.filter(func(event: AdventureEvent) -> bool: return event is ScreenOpenedEvent) \
			.map(func(event: ScreenOpenedEvent) -> StringName: return event.screen)


func test_pile_is_taken_in_passing() -> void:
	var events := _walk([Vector2i(2, 4), Vector2i(6, 4)])
	assert_eq(_types(events), [HeroMovedEvent.TYPE, ResourceGainedEvent.TYPE, ObjectTakenEvent.TYPE, HeroMovedEvent.TYPE])
	assert_eq((events[0] as HeroMovedEvent).path.back(), Vector2i(5, 4), "it is seen where the pile lies")
	var gained := events[1] as ResourceGainedEvent
	assert_eq([gained.player, gained.resource, gained.amount, gained.object_id], [1, &"gold", 500, MatchFixtures.PILE_A])
	assert_eq([(events[3] as HeroMovedEvent).from, (events[3] as HeroMovedEvent).path],
			[Vector2i(5, 4), [Vector2i(6, 4)] as Array[Vector2i]])
	assert_eq(_state.player(1).amount(&"gold"), 2500)
	assert_eq(_state.player(2).amount(&"gold"), 2000)
	assert_true(_state.is_taken(MatchFixtures.PILE_A))
	assert_eq(_state.hero(1).moves, 60 - 4 * 4, "taking it costs nothing")


func test_taken_pile_gives_nothing_again() -> void:
	_walk([Vector2i(2, 4), Vector2i(5, 4)])
	assert_eq(_types(_walk([Vector2i(5, 5), Vector2i(5, 4)])), [HeroMovedEvent.TYPE])
	assert_eq(_state.player(1).amount(&"gold"), 2500)


func test_claiming() -> void:
	var events := _walk([Vector2i(11, 8), MatchFixtures.MINE_ENTRANCE])
	assert_eq(_types(events), [HeroMovedEvent.TYPE, SiteClaimedEvent.TYPE])
	var claimed := events[1] as SiteClaimedEvent
	assert_eq([claimed.object_id, claimed.player, claimed.previous], [MatchFixtures.MINE, 1, 0])
	assert_eq(_state.owner_of(MatchFixtures.MINE), 1)
	assert_eq(_types(_walk([Vector2i(11, 8), MatchFixtures.MINE_ENTRANCE])), [HeroMovedEvent.TYPE], "already ours")
	_state.hero(1).cell = Vector2i(2, 4)
	events = _walk([Vector2i(12, 8), MatchFixtures.MINE_ENTRANCE], 2)
	assert_eq((events[1] as SiteClaimedEvent).previous, 1)
	assert_eq(_state.owner_of(MatchFixtures.MINE), 2, "taken over")


func test_windows_only_where_the_walk_ends() -> void:
	assert_eq(_types(_walk([Vector2i(2, 7), Vector2i(3, 8), Vector2i(5, 8)])), [HeroMovedEvent.TYPE], "passing by")
	var events := _walk([Vector2i(5, 8), Vector2i(3, 8)])
	assert_eq(_types(events), [HeroMovedEvent.TYPE, ScreenOpenedEvent.TYPE])
	var opened := events[1] as ScreenOpenedEvent
	assert_eq([opened.player, opened.hero_id, opened.object_id, opened.screen], [1, 1, MatchFixtures.MARKET, &"market"])


func test_chest_gives_gold_and_a_window() -> void:
	_state.beat(MatchFixtures.GUARD)
	var events := _walk([Vector2i(14, 3), Vector2i(14, 1)])
	assert_eq(_types(events),
			[HeroMovedEvent.TYPE, ResourceGainedEvent.TYPE, ScreenOpenedEvent.TYPE, ObjectTakenEvent.TYPE])
	assert_eq((events[2] as ScreenOpenedEvent).screen, &"chest")
	assert_eq(_state.player(1).amount(&"gold"), 3000)


func test_chest_in_passing_opens_no_window() -> void:
	_state.beat(MatchFixtures.GUARD)
	assert_eq(_screens(_walk([Vector2i(14, 3), Vector2i(14, 1), Vector2i(15, 1)])), [])
	assert_eq(_state.player(1).amount(&"gold"), 3000)


func test_a_training_ground_teaches_every_hero_once() -> void:
	_use(MatchFixtures.three_homes_builder(_rules).object(&"training_ground", Vector2i(5, 6)).build())
	var events := _walk([Vector2i(5, 8), Vector2i(6, 7)])
	assert_eq(_types(events), [HeroMovedEvent.TYPE, ExperienceGainedEvent.TYPE, ScreenOpenedEvent.TYPE])
	assert_eq([_screens(events), _state.hero(1).experience], [[&"training_ground"], 500])
	assert_eq(_types(_walk([Vector2i(5, 8), Vector2i(6, 7)])), [HeroMovedEvent.TYPE, ScreenOpenedEvent.TYPE], "only its window")
	assert_eq(_state.hero(1).experience, 500)
	_state.hero(1).cell = Vector2i(2, 4)
	assert_eq(_types(_walk([Vector2i(5, 8), Vector2i(6, 7), Vector2i(6, 8)], 2)),
			[HeroMovedEvent.TYPE, ExperienceGainedEvent.TYPE, HeroMovedEvent.TYPE], "another hero, in passing")
	assert_eq(_state.hero(2).experience, 500)


func test_visit_after_beating_a_guard() -> void:
	var events := _walk([Vector2i(15, 2), Vector2i(14, 1)])
	assert_eq(_types(events), [HeroMovedEvent.TYPE, GuardMetEvent.TYPE, GuardBeatenEvent.TYPE,
			ExperienceGainedEvent.TYPE, ResourceGainedEvent.TYPE,
			ScreenOpenedEvent.TYPE, ObjectTakenEvent.TYPE])


func test_no_visit_when_stopped_by_a_hostile_hero() -> void:
	# Id 12: a pile on the first tile of B.
	_use(MatchFixtures.three_homes_builder(_rules).object(&"pile_gold", Vector2i(8, 4)).build())
	_state.hero(3).cell = Vector2i(9, 5)
	assert_eq(_types(_walk([Vector2i(7, 4), Vector2i(9, 4)])), [HeroMovedEvent.TYPE, HeroesMetEvent.TYPE])
	assert_eq(_state.hero(1).cell, Vector2i(8, 4))
	assert_false(_state.is_taken(12))


func test_every_visit_effect_has_a_rule() -> void:
	for id in _rules.object_ids():
		for effect in _rules.object_def(id).on_visit:
			var context := VisitContext.new(_state, _state.hero(1), MatchFixtures.MARKET, true)
			effect.apply(context)
			assert_gt(context.events.size(), 0, "%s: %s" % [id, effect.describe()])
			# The window can be shown again without running the effect.
			var opened := _screens(context.events)
			assert_eq([] if effect.window(context.def) == &"" else [effect.window(context.def)], opened, id)
