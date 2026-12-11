extends GutTest
## Building a round's order (docs/design/turn-order-and-actions.md §1.1).


func _e(id: int, side: int, speed: int, commander: bool = false) -> TurnEntry:
	return TurnEntry.new(id, side, speed, commander)


func _build(entries: Array[TurnEntry], side_order: Array) -> Array[int]:
	return TurnOrder.build(entries, PackedInt32Array(side_order))


func test_side_order_rotates_each_round() -> void:
	var base := PackedInt32Array([1, 2, 3])
	assert_eq(TurnOrder.side_order_for_round(base, 1), PackedInt32Array([1, 2, 3]))
	assert_eq(TurnOrder.side_order_for_round(base, 2), PackedInt32Array([2, 3, 1]))
	assert_eq(TurnOrder.side_order_for_round(base, 3), PackedInt32Array([3, 1, 2]))
	assert_eq(TurnOrder.side_order_for_round(base, 4), PackedInt32Array([1, 2, 3]))


func test_faster_actors_go_first() -> void:
	var entries: Array[TurnEntry] = [_e(1, 1, 3), _e(2, 1, 7), _e(3, 2, 5)]
	assert_eq(_build(entries, [1, 2]), [2, 3, 1])


func test_speed_ties_follow_the_rotated_side_order() -> void:
	var entries: Array[TurnEntry] = [_e(1, 1, 5), _e(2, 2, 5), _e(3, 3, 5)]
	var base := PackedInt32Array([1, 2, 3])
	assert_eq(TurnOrder.build(entries, TurnOrder.side_order_for_round(base, 1)), [1, 2, 3])
	assert_eq(TurnOrder.build(entries, TurnOrder.side_order_for_round(base, 2)), [2, 3, 1])
	assert_eq(TurnOrder.build(entries, TurnOrder.side_order_for_round(base, 3)), [3, 1, 2])


func test_ties_within_a_side_go_by_id() -> void:
	var entries: Array[TurnEntry] = [_e(5, 1, 4), _e(2, 1, 4)]
	assert_eq(_build(entries, [1]), [2, 5])


func test_commander_goes_before_equal_speed_units_of_its_side() -> void:
	var entries: Array[TurnEntry] = [_e(1, 1, 5), _e(9, 1, 5, true), _e(2, 2, 5)]
	assert_eq(_build(entries, [1, 2]), [9, 1, 2])


func test_entries_cover_living_units_with_their_speed() -> void:
	var state := BattleBuilder.new().map(["...."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 6}) \
		.unit(2, Vector2i(2, 0)).with_stats({StatIds.SPEED: 4}).build()
	var dead := state.unit(2)
	dead.health.take_damage(1000, 1)
	state.kill_unit(dead)
	var entries := TurnOrder.entries_for(state)
	assert_eq(entries.size(), 1)
	assert_eq(entries[0].actor_id, 1)
	assert_eq(entries[0].speed, 6)
	assert_eq(entries[0].side, 1)
	assert_false(entries[0].is_commander)


## Unit 1 (side 1, speed 5), unit 2 (side 2, speed 3), commander 3 (side 1, speed 5).
func test_commander_goes_first_among_its_sides_equal_speed() -> void:
	var state := BattleBuilder.new().map(["...."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 5}) \
		.unit(2, Vector2i(2, 0)).with_stats({StatIds.SPEED: 3}) \
		.commander(1, {CommanderStatIds.SPEED: 5}).build()
	var cid := state.commander_of(1).id
	var entries := TurnOrder.entries_for(state)
	assert_eq(entries.size(), 3, "the commander has an entry")
	var entry: TurnEntry = entries.back()
	assert_eq([entry.actor_id, entry.side, entry.speed, entry.is_commander], [cid, 1, 5, true])
	assert_eq(TurnOrder.build(entries, PackedInt32Array([1, 2])), [cid, 1, 2])
