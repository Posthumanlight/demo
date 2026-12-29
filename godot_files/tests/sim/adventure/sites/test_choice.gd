extends GutTest
## A chest: one of several rewards (docs/strategic design/items-and-map-sites.md §4).

const Code := OrderResult.Code
const CHEST_TILE := Vector2i(14, 1)
const GOLD := 0
const EXPERIENCE := 1

var _rules := SiteFixtures.rules()
var _state: AdventureState
var _handler := ChooseHandler.new()


func before_each() -> void:
	_state = MatchFixtures.state(_rules)
	_state.beat(MatchFixtures.GUARD)


## Walks hero 1 to the chest, or over it.
func _walk(corners: Array[Vector2i]) -> Array:
	_state.hero(1).cell = corners[0]
	var move := MoveHeroHandler.new(ContactRules.create_default(), VisitService.new())
	return _types(move.apply(_state, MoveHeroOrder.new(1, 1, MatchFixtures.path(corners))))


func _types(events: Array[AdventureEvent]) -> Array:
	return events.map(func(event: AdventureEvent) -> StringName: return event.event_type())


func _choose(option: int) -> ChooseOrder:
	return ChooseOrder.new(1, 1, MatchFixtures.CHEST, option)


func _assert_refused(order: ChooseOrder, code: OrderResult.Code) -> void:
	var before := _state.to_dict()
	assert_eq(_handler.validate(_state, order).code, code, str(order.to_dict()))
	assert_eq(_state.to_dict(), before)


func test_the_chest_stays_until_the_choice() -> void:
	var before := _state.player(1).to_dict()
	assert_eq(_walk([Vector2i(14, 3), CHEST_TILE, Vector2i(15, 1)]), [HeroMovedEvent.TYPE], "passing over it")
	assert_eq(_walk([Vector2i(14, 3), CHEST_TILE]), [HeroMovedEvent.TYPE, ScreenOpenedEvent.TYPE])
	assert_false(_state.is_taken(MatchFixtures.CHEST))
	assert_eq(_state.player(1).to_dict(), before)


func test_taking_gold() -> void:
	_state.hero(1).cell = CHEST_TILE
	assert_true(_handler.validate(_state, _choose(GOLD)).is_ok())
	assert_eq(_types(_handler.apply(_state, _choose(GOLD))), [ResourceGainedEvent.TYPE, ObjectTakenEvent.TYPE])
	assert_eq([_state.player(1).amount(&"gold"), _state.hero(1).experience], [3000, 0])
	assert_true(_state.is_taken(MatchFixtures.CHEST))


func test_taking_experience() -> void:
	_state.hero(1).cell = CHEST_TILE
	assert_eq(_types(_handler.apply(_state, _choose(EXPERIENCE))), [ExperienceGainedEvent.TYPE, ObjectTakenEvent.TYPE])
	assert_eq([_state.player(1).amount(&"gold"), _state.hero(1).experience], [2000, 500])


func test_unknown_option() -> void:
	_state.hero(1).cell = CHEST_TILE
	for option: int in [-1, 2, 1 << 62]:
		_assert_refused(_choose(option), Code.NOT_ON_OFFER)


func test_only_once() -> void:
	_state.hero(1).cell = CHEST_TILE
	_handler.apply(_state, _choose(GOLD))
	_assert_refused(_choose(EXPERIENCE), Code.NOT_THERE)


func test_describe_and_problems() -> void:
	var choice := SiteFixtures.choice([SiteFixtures.gold(1000), SiteFixtures.experience(500)])
	assert_eq(choice.describe(), "Choice: 1000 gold or 500 experience")
	assert_eq(choice.options.map(func(option: VisitEffect) -> StringName: return option.gives()), [&"gold", &"experience"])
	assert_eq(choice.validate([&"gold"]), PackedStringArray())
	assert_eq(SiteFixtures.choice([SiteFixtures.gold(1)]).validate([&"gold"]), PackedStringArray(["a choice needs at least 2 options"]))
	assert_eq(SiteFixtures.choice([SiteFixtures.gold(0), null, SiteFixtures.trade(50)]).validate([&"gold"]), PackedStringArray([
		"the amount of gold must be >= 1", "empty option", "an option can't open a window"]))


## Otherwise one could take the reward again and again.
func test_a_choice_is_used_up() -> void:
	var def: MapObjectDef = _rules.object_def(&"training_ground").duplicate()
	def.on_visit = [SiteFixtures.choice([SiteFixtures.gold(1), SiteFixtures.gold(2)])]
	assert_eq(def.validate([&"gold"]), PackedStringArray(["object 'training_ground': a choice must be consumed"]))
