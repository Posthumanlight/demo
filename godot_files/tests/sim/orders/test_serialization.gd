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


func test_use_ability_order_round_trip_with_unit_and_cell_targets() -> void:
	var orders := BattleOrderCodec.create_default()
	var d := _json_round_trip(UseAbilityOrder.new(5, &"strike", AbilityTarget.unit(2)).to_dict())
	assert_eq(d["type"], "use_ability")
	var r := orders.decode(d)
	assert_true(r.is_ok(), str(r.errors))
	var back := r.value as UseAbilityOrder
	assert_eq([back.actor, back.actor_id(), back.ability_id, back.target.is_unit(), back.target.unit_id],
		[5, 5, &"strike", true, 2])
	var at_cell := UseAbilityOrder.from_dict(
		_json_round_trip(UseAbilityOrder.new(1, &"bombard", AbilityTarget.at_cell(Vector2i(3, 4))).to_dict()))
	assert_eq([at_cell.ability_id, at_cell.target.is_unit(), at_cell.target.cell], [&"bombard", false, Vector2i(3, 4)])


func test_ability_used_event_round_trip() -> void:
	var event := AbilityUsedEvent.new(5, &"bombard", AbilityTarget.at_cell(Vector2i(2, 0)), [2, 3],
		[Vector2i(2, 0), Vector2i(3, 0)])
	var d := _json_round_trip(event.to_dict())
	assert_eq(d["type"], "ability_used")
	var r := BattleEventCodec.create_default().decode(d)
	assert_true(r.is_ok(), str(r.errors))
	var back := r.value as AbilityUsedEvent
	assert_eq([back.actor_id, back.ability_id, back.target.cell, back.affected_ids, back.area_cells],
		[5, &"bombard", Vector2i(2, 0), [2, 3], [Vector2i(2, 0), Vector2i(3, 0)]])
	assert_eq(back.source_unit_id(), 5)
	assert_eq(back.target_unit_id(), BattleEvent.NO_UNIT)
	var on_unit := AbilityUsedEvent.new(5, &"strike", AbilityTarget.unit(2), [2], [Vector2i(2, 0)])
	assert_eq(on_unit.target_unit_id(), 2)
