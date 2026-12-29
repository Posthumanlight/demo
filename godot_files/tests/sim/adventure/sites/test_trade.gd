extends GutTest
## The market (docs/strategic design/resources-and-economy.md §3).

const Code := OrderResult.Code

var _rules := SiteFixtures.rules()
var _state: AdventureState
var _handler := TradeHandler.new()


func before_each() -> void:
	_state = MatchFixtures.state(_rules)
	_state.hero(1).cell = SiteFixtures.MARKET_DOOR


func _rate(give: StringName, want: StringName, percent := 50) -> Array:
	var rate := TradeRate.of(_rules.resource(give), _rules.resource(want), percent)
	return [rate.give_lot, rate.get_lot] if rate != null else []


func _trade(give: StringName, want: StringName, lots: int) -> TradeOrder:
	return TradeOrder.new(1, 1, MatchFixtures.MARKET, give, want, lots)


func _assert_refused(order: TradeOrder, code: OrderResult.Code) -> void:
	var before := _state.to_dict()
	assert_eq(_handler.validate(_state, order).code, code, str(order.to_dict()))
	assert_eq(_state.to_dict(), before)


func test_rates() -> void:
	assert_eq(_rate(&"gold", &"metals"), [200, 1])
	assert_eq(_rate(&"metals", &"gold"), [1, 50])
	assert_eq(_rate(&"gold", &"food"), [50, 1])
	assert_eq(_rate(&"food", &"gold"), [1, 12], "12.5 rounded in the market's favour")
	assert_eq(_rate(&"metals", &"materials"), [2, 1])
	assert_eq(_rate(&"metals", &"food"), [1, 2])
	assert_eq(_rate(&"food", &"metals"), [8, 1])
	assert_eq(_rate(&"gold", &"metals", 60), [167, 1], "166.7 rounded in the market's favour")


func test_never_a_profit() -> void:
	var traded := _rules.resources_in_order().filter(func(def: GameResourceDef) -> bool: return def.tradable)
	assert_eq(traded.size(), 4)
	var profits := PackedStringArray()
	for give: GameResourceDef in traded:
		for want: GameResourceDef in traded:
			for percent in range(1, 101):
				var rate := TradeRate.of(give, want, percent)
				if give == want:
					assert_null(rate)
				elif rate.get_lot < 1 or rate.give_lot < 1 \
						or rate.get_lot * want.value * 100 > rate.give_lot * give.value * percent:
					profits.append("%s to %s at %d %%" % [give.id, want.id, percent])
	assert_eq(profits, PackedStringArray())


func test_manpower_is_not_traded() -> void:
	assert_eq(_rate(&"manpower", &"gold"), [])
	assert_eq(_rate(&"gold", &"manpower"), [])
	assert_null(TradeRate.of(null, _rules.resource(&"gold"), 50), "an unknown resource")
	_assert_refused(_trade(&"manpower", &"gold", 1), Code.NOT_ON_OFFER)
	_assert_refused(_trade(&"gold", &"mana", 1), Code.NOT_ON_OFFER)
	_assert_refused(_trade(&"gold", &"gold", 1), Code.NOT_ON_OFFER)


func test_trade() -> void:
	var order := _trade(&"gold", &"metals", 5)
	assert_true(_handler.validate(_state, order).is_ok())
	var events := _handler.apply(_state, order)
	assert_eq([_state.player(1).amount(&"gold"), _state.player(1).amount(&"metals")], [1000, 15])
	assert_eq(_state.player(2).amount(&"gold"), 2000)
	assert_eq(events.map(func(event: AdventureEvent) -> StringName: return event.event_type()),
			[ResourcesPaidEvent.TYPE, ResourceGainedEvent.TYPE])
	assert_eq((events[0] as ResourcesPaidEvent).amounts, {&"gold": 1000} as Dictionary[StringName, int])
	assert_eq((events[1] as ResourceGainedEvent).amount, 5)


func test_too_poor() -> void:
	assert_true(_handler.validate(_state, _trade(&"gold", &"metals", 10)).is_ok(), "all of it")
	_assert_refused(_trade(&"gold", &"metals", 11), Code.NOT_ENOUGH_RESOURCE)


func test_absurd_amounts_are_refused() -> void:
	for lots: int in [0, -1, TradeOrder.MAX_LOTS + 1, 1 << 62]:
		_assert_refused(_trade(&"gold", &"metals", lots), Code.NOT_ON_OFFER)


func test_the_share_belongs_to_the_market() -> void:
	var content := SiteFixtures.content()
	SiteFixtures.offer(content, &"market", [SiteFixtures.trade(100)])
	_rules = AdventureRules.create(content).value
	before_each()
	_handler.apply(_state, _trade(&"gold", &"metals", 5))
	assert_eq(_state.player(1).amount(&"gold"), 1500)
	_rules = SiteFixtures.rules()


func test_describe_and_problems() -> void:
	assert_string_contains(SiteFixtures.trade(50).describe(), "50 %")
	assert_eq(SiteFixtures.trade(50).validate([]), PackedStringArray())
	for percent: int in [0, 101]:
		assert_eq(SiteFixtures.trade(percent).validate([]), PackedStringArray(["the market must return 1 to 100 percent"]))
