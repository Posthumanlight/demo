extends GutTest
## Orders and events of the adventure map in their serialized form (network, replays).

var _events := AdventureEventCodec.create_default()
var _orders := AdventureOrderCodec.create_default()


func test_every_order_and_event_is_registered() -> void:
	assert_eq(CodecChecks.missing(&"AdventureEvent", _events), [] as Array[String])
	assert_eq(CodecChecks.missing(&"AdventureOrder", _orders), [] as Array[String])


func _assert_round_trip(item: RefCounted, codec: SimTypeCodec) -> void:
	var read := codec.decode(CodecChecks.json(item.call(&"to_dict")))
	assert_true(read.is_ok(), str(read.errors))
	assert_eq((read.value as RefCounted).call(&"to_dict"), item.call(&"to_dict"))
	assert_eq((read.value as RefCounted).get_script(), item.get_script())


func test_orders_round_trip() -> void:
	_assert_round_trip(MoveHeroOrder.new(2, 5, [Vector2i(1, 2), Vector2i(2, 3)]), _orders)
	_assert_round_trip(EndDayOrder.new(3), _orders)
	_assert_round_trip(VoteOrder.new(3, false), _orders)


func test_events_round_trip() -> void:
	for event: AdventureEvent in [
		HeroMovedEvent.new(1, Vector2i(1, 2), [Vector2i(2, 2)]),
		GuardMetEvent.new(1, 11, 300),
		GuardBeatenEvent.new(1, 11),
		HeroesMetEvent.new(1, 2, 3),
		ResourceGainedEvent.new(1, &"gold", 500, 5),
		ObjectTakenEvent.new(1, 5),
		SiteClaimedEvent.new(1, 7, 1, 2),
		ScreenOpenedEvent.new(1, 2, 10, &"market"),
		IncomePaidEvent.new(1, {&"gold": 500, &"food": 10}),
		DayStartedEvent.new(4),
		TurnModeChangedEvent.new(AdventureMatch.Mode.SEQUENTIAL),
		TurnsClashedEvent.new(TurnClash.create(1, 3, TurnClash.Kind.USED, 7)),
		VoteCastEvent.new(2, true),
	]:
		_assert_round_trip(event, _events)


func test_only_exclusive_things_are_used() -> void:
	assert_eq(GuardBeatenEvent.new(1, 11).used_id(), 11)
	assert_eq(ObjectTakenEvent.new(1, 5).used_id(), 5)
	assert_eq(SiteClaimedEvent.new(1, 7, 1, 2).used_id(), 7)
	assert_eq(ScreenOpenedEvent.new(1, 2, 10, &"market").used_id(), 0)
	assert_eq(GuardMetEvent.new(1, 11, 300).used_id(), 0)
	assert_eq(HeroMovedEvent.new(1, Vector2i.ZERO, [Vector2i.ONE]).used_id(), 0)
