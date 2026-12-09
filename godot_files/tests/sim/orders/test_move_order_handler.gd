extends GutTest
## Move order validation and application (docs/design/combat-map.md §10, §12).

const Code = OrderResult.Code

var services: BattleServices


func before_each() -> void:
	services = BattleServices.create_default()


func _move(state: BattleState, unit_id: int, path: Array[Vector2i]) -> OrderResult:
	return services.processor.process(state, MoveOrder.new(unit_id, path))


func _corridor() -> BattleState:
	return BattleBuilder.new().map(["......", "..W...", "......"]).unit(1, Vector2i(0, 0), 1, 5).build()


func test_valid_move_moves_unit_and_emits_event() -> void:
	var state := _corridor()
	var r := _move(state, 1, [Vector2i(1, 0), Vector2i(2, 0)])
	assert_true(r.is_ok(), r.message)
	assert_eq(state.unit(1).anchor, Vector2i(2, 0))
	assert_eq(r.events.size(), 1)
	var e := r.events[0] as UnitMovedEvent
	assert_not_null(e)
	assert_eq(e.unit_id, 1)
	assert_eq(e.from, Vector2i(0, 0))
	assert_eq(e.path, [Vector2i(1, 0), Vector2i(2, 0)])


func test_unknown_unit() -> void:
	assert_eq(_move(_corridor(), 99, [Vector2i(1, 0)]).code, Code.UNKNOWN_UNIT)


func test_empty_path() -> void:
	assert_eq(_move(_corridor(), 1, []).code, Code.EMPTY_PATH)


func test_not_adjacent() -> void:
	assert_eq(_move(_corridor(), 1, [Vector2i(2, 0)]).code, Code.NOT_ADJACENT)


func test_standing_still_is_not_a_step() -> void:
	assert_eq(_move(_corridor(), 1, [Vector2i(0, 0)]).code, Code.NOT_ADJACENT)


func test_blocked_by_wall() -> void:
	assert_eq(_move(_corridor(), 1, [Vector2i(1, 1), Vector2i(2, 1)]).code, Code.BLOCKED)


func test_blocked_by_corner_cutting() -> void:
	assert_eq(_move(_corridor(), 1, [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 1)]).code, Code.BLOCKED)


func test_over_budget() -> void:
	var path: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0),
		Vector2i(5, 0), Vector2i(5, 1)]
	assert_eq(_move(_corridor(), 1, path).code, Code.OVER_BUDGET)


func test_cannot_stop_on_ally() -> void:
	var state := BattleBuilder.new().map(["..."]).unit(1, Vector2i(0, 0)).unit(1, Vector2i(1, 0)).build()
	assert_eq(_move(state, 1, [Vector2i(1, 0)]).code, Code.CANNOT_STOP)
	assert_true(_move(state, 1, [Vector2i(1, 0), Vector2i(2, 0)]).is_ok(), "passing through is fine")


func test_rejected_order_leaves_state_untouched() -> void:
	var state := _corridor()
	var r := _move(state, 1, [Vector2i(1, 0), Vector2i(3, 0)])
	assert_false(r.is_ok())
	assert_eq(r.events.size(), 0)
	assert_eq(state.unit(1).anchor, Vector2i(0, 0))
	assert_eq(state.occupancy.unit_at(Vector2i(0, 0)), 1)


func test_path_from_pathfinder_is_always_accepted() -> void:
	var state := BattleBuilder.new().map(["........", ".,,..W..", "..W..,..", "...~...."]) \
		.unit(1, Vector2i(0, 0), 1, 6).unit(1, Vector2i(1, 0)).unit(2, Vector2i(4, 0)).build()
	var reach := services.pathfinder.reachable(state, state.unit(1))
	for anchor in reach.stoppable_anchors():
		var order := MoveOrder.new(1, reach.path_to(anchor))
		var r := services.processor.validate(state, order)
		assert_true(r.is_ok(), "path to %s rejected: %s" % [anchor, r.message])


func test_unsupported_order_type() -> void:
	var processor := BattleOrderProcessor.new()
	assert_eq(processor.process(_corridor(), MoveOrder.new(1, [Vector2i(1, 0)])).code, Code.UNSUPPORTED_ORDER)


func test_unknown_movement_mode() -> void:
	var state := BattleBuilder.new().map([".."]).unit(1, Vector2i(0, 0), 1, 5, &"teleport").build()
	assert_eq(_move(state, 1, [Vector2i(1, 0)]).code, Code.UNKNOWN_MOVEMENT_MODE)
