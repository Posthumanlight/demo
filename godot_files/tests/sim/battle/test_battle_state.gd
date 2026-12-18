extends GutTest
## Commanders in BattleState (docs/design/commanders-in-battle.md).

const TP := &"tactics_points"


func _state() -> BattleState:
	return BattleBuilder.new().map(["...."]) \
		.unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 0)) \
		.commander(1, {CommanderStatIds.MAX_TACTICS_POINTS: 10}).commander(2).build()


func test_commander_is_not_a_unit() -> void:
	var state := _state()
	var cid := state.commander_of(1).id
	assert_null(state.unit(cid))
	for x in 4:
		assert_ne(state.occupancy.unit_at(Vector2i(x, 0)), cid)
	for u in state.sorted_units():
		assert_ne(u.id, cid)
	assert_eq(state.actor(cid), state.commander_of(1))


func test_sorted_actors_lists_units_and_commanders_by_id() -> void:
	var ids: Array[int] = []
	for a in _state().sorted_actors():
		ids.append(a.id)
	assert_eq(ids, [1, 2, 3, 4])


func test_commander_leaves_when_its_side_is_wiped() -> void:
	var b := BattleBuilder.new().map(["..."]).unit(1, Vector2i(0, 0)) \
		.with_stats({StatIds.ATTACK: 50}).unit(2, Vector2i(1, 0)) \
		.with_stats({StatIds.HP: 1}).count(1).commander(2)
	var state := b.build()
	var services := BattleServices.create_default()
	var attacker := state.unit(1)
	services.damage.deal(state, DamageRequest.for_attack(attacker, state.unit(2), BasicAttack.profile_for(attacker)))
	assert_null(state.unit(2), "the stack died")
	assert_null(state.actor(state.commander_of(2).id))
	assert_false(state.side_in_battle(2))
	assert_true(state.side_in_battle(1))
	assert_not_null(state.commander(state.commander_of(2).id), "raw access still works")


func test_side_without_units_has_its_commander_out_from_the_start() -> void:
	var state := BattleBuilder.new().map(["..."]).unit(1, Vector2i(0, 0)).commander(1).commander(2).build()
	var cid := state.commander_of(2).id
	assert_false(state.side_in_battle(2))
	assert_null(state.actor(cid))
	for a in state.sorted_actors():
		assert_ne(a.id, cid)


func test_side_pool_is_the_commanders_tactics_points() -> void:
	var state := _state()
	assert_eq(state.side_pool(1, TP).current, 10)
	assert_null(state.side_pool(3, TP))
	assert_null(state.side_pool(1, &"nope"))


func test_side_of_unit_corpse_and_commander() -> void:
	var state := _state()
	assert_eq(state.side_of(1), 1)
	assert_eq(state.side_of(2), 2)
	assert_eq(state.side_of(state.commander_of(2).id), 2)
	state.kill_unit(state.unit(2))
	assert_eq(state.side_of(2), 2, "a corpse keeps its side")
	assert_eq(state.side_of(999), 0)


func test_can_place_ignores_own_cells() -> void:
	var state := BattleBuilder.new().map(["....", "....", "...."]) \
		.unit(1, Vector2i(0, 0), 2).unit(1, Vector2i(3, 0)).unit(2, Vector2i(3, 2)).build()
	assert_true(state.can_place(Vector2i(1, 0), 2, 1), "shifting a 2x2 onto its own cells")
	assert_false(state.can_place(Vector2i(2, 0), 2, 1), "a friendly unit is in the way")
	assert_false(state.can_place(Vector2i(1, 0), 2, -1), "its own cells count when nobody is ignored")
	assert_false(state.can_place(Vector2i(3, 2), 2, 1), "out of bounds")
