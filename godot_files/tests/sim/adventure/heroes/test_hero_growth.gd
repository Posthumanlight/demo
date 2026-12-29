extends GutTest
## Experience and levels (docs/strategic design/heroes.md §5).

var _rules := SiteFixtures.rules()
var _state: AdventureState


func before_each() -> void:
	_state = MatchFixtures.state(_rules)


func _types(events: Array[AdventureEvent]) -> Array:
	return events.map(func(event: AdventureEvent) -> StringName: return event.event_type())


func test_levels() -> void:
	var growth := TalentFixtures.growth([1000, 2000, 3200])
	var levels := {0: 1, 999: 1, 1000: 2, 1999: 2, 2000: 3, 3200: 4, 1000000: 4}
	for experience: int in levels:
		assert_eq(growth.level_at(experience), levels[experience], str(experience))


func test_gaining_experience() -> void:
	var hero := _state.hero(1)
	assert_eq([hero.level(), hero.open_choices()], [1, 0])
	var events := HeroGrowth.gain(hero, 999, 8)
	assert_eq(_types(events), [ExperienceGainedEvent.TYPE])
	var gained := events[0] as ExperienceGainedEvent
	assert_eq([gained.player, gained.hero_id, gained.amount, gained.source_id], [1, 1, 999, 8])
	events = HeroGrowth.gain(hero, 1, 8)
	assert_eq(_types(events), [ExperienceGainedEvent.TYPE, HeroLevelledEvent.TYPE])
	assert_eq((events[1] as HeroLevelledEvent).level, 2)
	assert_eq([hero.level(), hero.open_choices()], [2, 1])
	assert_eq(_types(HeroGrowth.gain(hero, 0, 8)), [], "nothing is no event")


func test_two_levels_at_once() -> void:
	var hero := _state.hero(1)
	HeroGrowth.gain(hero, 900, 8)
	var events := HeroGrowth.gain(hero, 1100, 8)
	assert_eq(_types(events), [ExperienceGainedEvent.TYPE, HeroLevelledEvent.TYPE])
	assert_eq((events[1] as HeroLevelledEvent).level, 3)
	assert_eq(hero.open_choices(), 2)


func test_experience_bonus() -> void:
	var hero := _state.hero(1)
	hero.learn(&"study_1")
	assert_eq((HeroGrowth.gain(hero, 500, 8)[0] as ExperienceGainedEvent).amount, 550)
	assert_eq(hero.experience, 550)


## The guard of MatchFixtures has a strength of 300.
func test_a_beaten_guard_gives_its_strength() -> void:
	_state.hero(1).cell = Vector2i(11, 1)
	var move := MoveHeroHandler.new(ContactRules.create_default(), VisitService.new())
	var events := move.apply(_state, MoveHeroOrder.new(1, 1, [Vector2i(12, 1)]))
	assert_eq(_types(events),
			[HeroMovedEvent.TYPE, GuardMetEvent.TYPE, GuardBeatenEvent.TYPE, ExperienceGainedEvent.TYPE])
	assert_eq(_state.hero(1).experience, 300)


func test_growth_problems_are_reported() -> void:
	assert_eq(TalentFixtures.growth([1000, 2000]).validate(), PackedStringArray())
	assert_eq(TalentFixtures.growth([]).validate(), PackedStringArray(["hero growth: no levels"]))
	assert_eq(TalentFixtures.growth([1000, 1000]).validate(),
			PackedStringArray(["hero growth: every level must need more experience than the one before"]))
	assert_eq(TalentFixtures.growth([0]).validate(),
			PackedStringArray(["hero growth: every level must need more experience than the one before"]))
	var nothing := TalentFixtures.growth([1000])
	nothing.offers_deeper = 0
	nothing.offers_new = 0
	assert_eq(nothing.validate(), PackedStringArray(["hero growth: a level must offer at least one talent"]))
