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


func test_unit_moved_event_round_trip() -> void:
	var event := UnitMovedEvent.new(3, Vector2i(0, 0), [Vector2i(1, 1)])
	var d := _json_round_trip(event.to_dict())
	assert_eq(d["type"], "unit_moved")
	var back := UnitMovedEvent.from_dict(d)
	assert_eq(back.unit_id, 3)
	assert_eq(back.from, Vector2i(0, 0))
	assert_eq(back.path, [Vector2i(1, 1)])
