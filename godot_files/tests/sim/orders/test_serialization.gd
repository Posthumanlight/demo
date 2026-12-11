extends GutTest
## Orders and events survive a JSON round trip (network and replay format).


func _json_round_trip(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


func test_move_order_round_trip() -> void:
	var order := MoveOrder.new(7, [Vector2i(1, 2), Vector2i(2, 3)])
	var d := _json_round_trip(order.to_dict())
	assert_eq(d["type"], "move")
	assert_eq(int(d["v"]), BattleOrder.VERSION)
	var back := MoveOrder.from_dict(d)
	assert_eq(back.unit_id, 7)
	assert_eq(back.path, [Vector2i(1, 2), Vector2i(2, 3)])


func test_attack_order_round_trip_with_and_without_a_path() -> void:
	var in_place := AttackOrder.from_dict(_json_round_trip(AttackOrder.new(1, 2).to_dict()))
	assert_eq([in_place.unit_id, in_place.target_id, in_place.path], [1, 2, []])
	var d := _json_round_trip(AttackOrder.new(1, 2, [Vector2i(1, 0), Vector2i(2, 1)]).to_dict())
	assert_eq(d["type"], "attack")
	var moved := AttackOrder.from_dict(d)
	assert_eq(moved.path, [Vector2i(1, 0), Vector2i(2, 1)])


func test_order_interrupted_event_round_trip() -> void:
	var event := OrderInterruptedEvent.new(4, AttackOrder.TYPE, OrderResult.Code.UNKNOWN_UNIT, "no unit 4")
	var r := BattleEventCodec.create_default().decode(_json_round_trip(event.to_dict()))
	assert_true(r.is_ok(), str(r.errors))
	var back := r.value as OrderInterruptedEvent
	assert_eq([back.unit_id, back.stage_type, back.code, back.reason], [4, AttackOrder.TYPE, OrderResult.Code.UNKNOWN_UNIT, "no unit 4"])


func test_unit_moved_event_round_trip() -> void:
	var event := UnitMovedEvent.new(3, Vector2i(0, 0), [Vector2i(1, 1)])
	var d := _json_round_trip(event.to_dict())
	assert_eq(d["type"], "unit_moved")
	var back := UnitMovedEvent.from_dict(d)
	assert_eq(back.unit_id, 3)
	assert_eq(back.from, Vector2i(0, 0))
	assert_eq(back.path, [Vector2i(1, 1)])
