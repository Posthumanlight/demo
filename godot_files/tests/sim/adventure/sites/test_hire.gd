extends GutTest
## Mercenary camps (docs/strategic design/armies.md §2). The units and their powers are ArmyFixtures', a creature costs ten times
## its power.

const Code := OrderResult.Code
const CAMP := SiteFixtures.CAMP

## Only two unit types, so every camp has both.
var _rules := SiteFixtures.rules({"weak": 8, "strong": 26})
var _state: AdventureState
var _handler := HireHandler.new()


func before_each() -> void:
	_state = SiteFixtures.state_with_camp(_rules)
	_state.hero(1).cell = SiteFixtures.CAMP_DOOR


func _hire(unit: StringName, count: int) -> HireOrder:
	return HireOrder.new(1, 1, CAMP, unit, count)


func _do(unit: StringName, count: int) -> Array[AdventureEvent]:
	var check := _handler.validate(_state, _hire(unit, count))
	assert_true(check.is_ok(), check.message)
	return _handler.apply(_state, _hire(unit, count))


func _assert_refused(order: HireOrder, code: OrderResult.Code) -> void:
	var before := _state.to_dict()
	assert_eq(_handler.validate(_state, order).code, code, str(order.to_dict()))
	assert_eq(_state.to_dict(), before)


## Unit id -> how many are left.
func _offer(state := _state) -> Dictionary:
	var out := {}
	for stack in HireOffers.of(state, CAMP):
		out[stack.unit_id] = stack.count
	return out


## The offers of the first `weeks` weeks.
func _offers(state: AdventureState, weeks: int) -> Array:
	var out := []
	for week in weeks:
		state.day = 1 + week * 7
		out.append(_offer(state))
	return out


func test_counts_are_worth_150() -> void:
	var seen := {}
	for offer: Dictionary in _offers(SiteFixtures.state_with_camp(SiteFixtures.rules()), 60):
		assert_eq(offer.size(), 2, "always two different ones")
		seen.merge(offer)
	assert_eq(seen, {&"weak": 19, &"fair": 15, &"strong": 6, &"mighty": 4}, "and every unit comes up")


func test_same_week_same_offer() -> void:
	var state := SiteFixtures.state_with_camp(SiteFixtures.rules())
	var first := _offer(state)
	state.day = 7
	assert_eq(_offer(state), first)
	assert_eq(_offer(state.copy()), first)
	assert_eq(HireOffers.of(state, MatchFixtures.MARKET), [] as Array[ArmyStack], "a market hires nobody out")


func test_the_seed_and_the_camp_matter() -> void:
	var rules := SiteFixtures.rules()
	var map := SiteFixtures.map_with_camp(rules)
	var one := _offers(MatchFixtures.state_on(map, rules, 1), 20)
	assert_eq(_offers(MatchFixtures.state_on(map, rules, 1), 20), one)
	assert_ne(_offers(MatchFixtures.state_on(map, rules, 2), 20), one)


func test_hiring() -> void:
	var events := _do(&"strong", 2)
	assert_eq(_state.player(1).amount(&"gold"), 1480)
	assert_eq(_state.hero(1).army.stacks.map(func(stack: ArmyStack) -> Array: return [stack.unit_id, stack.count]),
			[[&"strong", 2]])
	assert_eq(_offer(), {&"weak": 19, &"strong": 4})
	assert_eq(events.map(func(event: AdventureEvent) -> StringName: return event.event_type()),
			[ResourcesPaidEvent.TYPE, UnitsHiredEvent.TYPE])
	var hired := events[1] as UnitsHiredEvent
	assert_eq([hired.player, hired.hero_id, hired.object_id, hired.unit_id, hired.count], [1, 1, CAMP, &"strong", 2])


func test_joins_the_stack() -> void:
	_do(&"strong", 2)
	_do(&"weak", 1)
	_do(&"strong", 3)
	assert_eq(_state.hero(1).army.stacks.map(func(stack: ArmyStack) -> int: return stack.count), [5, 1])


func test_more_than_there_are() -> void:
	_do(&"strong", 5)
	_assert_refused(_hire(&"strong", 2), Code.NOT_ON_OFFER)
	_do(&"strong", 1)
	assert_eq(_offer()[&"strong"], 0, "still listed, hired out")
	_assert_refused(_hire(&"strong", 1), Code.NOT_ON_OFFER)


func test_absurd_amounts_are_refused() -> void:
	for count: int in [0, -1, 1 << 62]:
		_assert_refused(_hire(&"weak", count), Code.NOT_ON_OFFER)
	_assert_refused(_hire(&"dragon", 1), Code.NOT_ON_OFFER)


func test_too_poor() -> void:
	_state.player(1).pay({&"gold": 1500})
	_do(&"strong", 1)
	_assert_refused(_hire(&"strong", 1), Code.NOT_ENOUGH_RESOURCE)


## Nine unit types: two on offer, the other seven in the army.
func test_a_full_army() -> void:
	var powers := {}
	for i in 9:
		powers["unit_%d" % i] = 20
	_state = SiteFixtures.state_with_camp(SiteFixtures.rules(powers))
	var hero := _state.hero(1)
	hero.cell = SiteFixtures.CAMP_DOOR
	var offered := _offer().keys()
	for id: String in powers:
		if not offered.has(StringName(id)):
			hero.army.add(StringName(id), 1)
	assert_eq(hero.army.stacks.size(), 7)
	_assert_refused(_hire(offered[0], 1), Code.ARMY_FULL)
	hero.army.stacks[0].unit_id = offered[0]
	_do(offered[0], 1)
	assert_eq(hero.army.stacks[0].count, 2, "a type it has already is no problem")


func test_a_new_week_fills_the_camp() -> void:
	_do(&"strong", 6)
	for day in range(1, 7):
		_state.day = day
		NewWeekStep.new().run(_state)
	assert_eq(_offer()[&"strong"], 0)
	_state.day = 7
	NewWeekStep.new().run(_state)
	assert_eq(_offer(), {&"weak": 19, &"strong": 6})


## Both start in the camp's territory, so meeting there is no clash by itself.
func test_two_players_at_one_camp_clash() -> void:
	_state.hero(1).cell = Vector2i(4, 8)
	_state.hero(2).cell = Vector2i(6, 8)
	var play := MatchDriver.new(_state)
	play.walk(1, 1, [SiteFixtures.CAMP_DOOR])
	play.walk(2, 2, [SiteFixtures.CAMP_DOOR])
	for player: int in [1, 2]:
		play.submit(HireOrder.new(player, player, CAMP, &"weak", 1))
	assert_eq(play.refused, PackedStringArray())
	play.end_all([1, 2, 3])
	assert_eq(play.adventure.mode, AdventureMatch.Mode.SEQUENTIAL)
	var clash := (play.news(1)[0] as TurnsClashedEvent).clash
	assert_eq([clash.kind, clash.id], [TurnClash.Kind.USED, CAMP])


func test_describe_and_problems() -> void:
	assert_string_contains(SiteFixtures.hire(2, 150).describe(), "2 unit types")
	assert_eq(SiteFixtures.hire(2, 150).validate([]), PackedStringArray())
	assert_eq(SiteFixtures.hire(0, 0).validate([]), PackedStringArray([
		"a camp hires out 1 to 7 unit types", "the worth of a stack must be >= 1"]))
