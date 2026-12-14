extends GutTest
## Resurrect (abilities.md §6): HP that revives creatures of an own-side stack up to starting_count, or brings
## a destroyed stack back from its corpse (old cells if free, else the nearest free anchor within 3); a revived
## stack acts from the next round (turn-order-and-actions.md §1.2).

const Code = OrderResult.Code
const TP := CommanderStatIds.TACTICS_POINTS

var services: BattleServices


func before_each() -> void:
	services = BattleServices.create_default()


## Map (W = high wall at (1,0)):
##   . W 2 . . . . .
##   . . 1 . . . . .
##   . . . . . 4 . 3
## Side 1: unit 1 (speed 5, 8 × hp 10), unit 2 (speed 3), unit 4 (speed 2) and the commander (speed 10,
## TP 30, magic 3). Side 2: unit 3 (speed 1). Order: commander, 1, 2, 4, 3.
func _battle(ability: AbilityDef = AbilityFixtures.resurrect()) -> BattleState:
	var abilities: Array[AbilityDef] = [ability, AbilityFixtures.rally()]
	var state := BattleBuilder.new().map([".W......", "........", "........"]) \
		.unit(1, Vector2i(2, 1)).with_stats({StatIds.SPEED: 5, StatIds.HP: 10}).count(8) \
		.unit(1, Vector2i(2, 0)).with_stats({StatIds.SPEED: 3}) \
		.unit(2, Vector2i(7, 2)).with_stats({StatIds.SPEED: 1}) \
		.unit(1, Vector2i(5, 2)).with_stats({StatIds.SPEED: 2}) \
		.commander(1, {CommanderStatIds.SPEED: 10, CommanderStatIds.MAX_TACTICS_POINTS: 30, CommanderStatIds.MAGIC: 3}, abilities) \
		.build()
	services.engine.start_battle(state)
	return state


func _resurrect(state: BattleState, unit_id: int) -> OrderResult:
	return services.engine.submit(state,
		UseAbilityOrder.new(state.commander_of(1).id, &"resurrect", AbilityTarget.unit(unit_id)))


func _end_turn(state: BattleState) -> OrderResult:
	return services.engine.submit(state, EndTurnOrder.new(state.turns.active_id()))


## Destroys a stack through the damage pipeline (test setup, outside the turn flow).
func _kill(state: BattleState, id: int) -> void:
	var request := DamageRequest.new(null, state.unit(id))
	request.flat_amount = 1_000_000
	request.ignores_defence = true
	services.damage.deal(state, request)
	assert_not_null(state.corpse(id), "setup: unit %d is a corpse" % id)


static func _of_type(events: Array[BattleEvent], type: Variant) -> Array:
	return events.filter(func(e: BattleEvent) -> bool: return is_instance_of(e, type))


## Everything a rejected Resurrect must leave untouched.
static func _snapshot(state: BattleState) -> Dictionary:
	var t := state.turns
	var hp := {}
	for unit in state.sorted_units():
		hp[unit.id] = [unit.health.count, unit.health.top_hp, unit.anchor]
	var corpses := []
	for corpse in state.sorted_corpses():
		corpses.append(corpse.id)
	return {
		"tp": state.side_pool(1, TP).current,
		"draws": state.random.draws,
		"turns": [t.round_number, t.order.duplicate(), t.index, t.moved, t.actions_used, t.actions_allowed, t.ended],
		"hp": hp,
		"corpses": corpses,
	}


# --- A living stack -----------------------------------------------------------------------------------

func test_a_damaged_stack_gets_its_creatures_back_up_to_starting_count() -> void:
	var state := _battle()
	var unit := state.unit(1)
	unit.health.take_damage(40, 10)
	assert_eq(unit.health.count, 4, "setup: 4 of 8 left")
	var r := _resurrect(state, 1)  # 20 + 3 × 1000 % = 50 HP
	assert_true(r.is_ok(), r.message)
	assert_eq([unit.health.count, unit.health.top_hp], [8, 10], "40 + 50 HP, capped at 8 × 10")
	var changed := _of_type(r.events, UnitHealthChangedEvent)
	assert_eq(changed.size(), 1)
	assert_eq([(changed[0] as UnitHealthChangedEvent).unit_id, (changed[0] as UnitHealthChangedEvent).count], [1, 8])
	assert_eq(_of_type(r.events, UnitRevivedEvent).size(), 0, "a living stack is not 'revived'")
	assert_eq(state.side_pool(1, TP).current, 20, "TP 10 paid")
	assert_eq(state.turns.active_id(), 1, "Resurrect ends the commander's turn; unit 1 keeps its slot")


func test_a_full_hp_own_stack_is_an_invalid_target_and_spends_nothing() -> void:
	var state := _battle()
	var cid := state.commander_of(1).id
	var before := _snapshot(state)
	var r := _resurrect(state, 2)
	assert_eq(r.code, Code.INVALID_TARGET, r.message)
	assert_eq(r.events.size(), 0)
	assert_eq(_snapshot(state), before, "a rejected Resurrect changes nothing")
	var order := UseAbilityOrder.new(cid, &"resurrect", AbilityTarget.unit(2))
	assert_eq(services.abilities.preview(state, order).result.code, Code.INVALID_TARGET, "the preview agrees")


func test_a_stack_missing_only_top_hp_is_a_valid_target() -> void:
	var state := _battle()
	state.unit(1).health.take_damage(3, 10)
	assert_eq(state.unit(1).health.count, 8, "setup: all 8 alive, the top one hurt")
	assert_true(_resurrect(state, 1).is_ok())
	assert_eq(state.unit(1).health.top_hp, 10)


# --- A destroyed stack ----------------------------------------------------------------------------------

func test_a_destroyed_stack_with_free_cells_returns_in_place() -> void:
	var state := _battle(AbilityFixtures.resurrect(15))  # 15 + 30 = 45 HP
	_kill(state, 1)
	var r := _resurrect(state, 1)
	assert_true(r.is_ok(), r.message)
	var unit := state.unit(1)
	assert_not_null(unit, "unit 1 is a living unit again")
	assert_null(state.corpse(1), "and no longer a corpse")
	assert_eq(unit.anchor, Vector2i(2, 1), "on its old cells")
	assert_eq(state.occupancy.unit_at(Vector2i(2, 1)), 1)
	assert_eq([unit.health.count, unit.health.top_hp], [5, 5], "45 HP = ceil(45 / 10) = 5 creatures, top 5")
	var revived := _of_type(r.events, UnitRevivedEvent)
	assert_eq(revived.size(), 1)
	var e := revived[0] as UnitRevivedEvent
	assert_eq([e.unit_id, e.anchor, e.count, e.top_hp], [1, Vector2i(2, 1), 5, 5])
	var i_revived := r.events.find(e)
	var changed := _of_type(r.events, UnitHealthChangedEvent)
	assert_eq(changed.size(), 1)
	assert_gt(r.events.find(changed[0]), i_revived, "unit_revived, then unit_health_changed")


func test_a_revived_stack_is_capped_at_starting_count() -> void:
	var state := _battle(AbilityFixtures.resurrect(500))
	_kill(state, 1)
	assert_true(_resurrect(state, 1).is_ok())
	assert_eq([state.unit(1).health.count, state.unit(1).health.top_hp], [8, 10])


func test_a_revived_stack_counts_as_living_for_its_side() -> void:
	var state := _battle()
	_kill(state, 1)
	assert_true(_resurrect(state, 1).is_ok())
	_kill(state, 2)
	_kill(state, 4)
	assert_true(state.side_in_battle(1), "unit 1 keeps side 1 in the battle")
	assert_not_null(state.actor(state.commander_of(1).id), "and its commander")


func test_occupied_cells_send_it_to_the_nearest_free_anchor() -> void:
	var state := _battle()
	_kill(state, 1)
	state.move_unit(state.unit(4), Vector2i(2, 1))  # unit 4 now stands on the corpse's cell
	# Distance 1 candidates in (y, x) order: (1,0) wall, (2,0) unit 2, (3,0) free.
	var r := _resurrect(state, 1)
	assert_true(r.is_ok(), r.message)
	assert_eq(state.unit(1).anchor, Vector2i(3, 0))
	assert_eq(state.occupancy.unit_at(Vector2i(3, 0)), 1)
	assert_eq(state.occupancy.unit_at(Vector2i(2, 1)), 4, "unit 4 stays where it is")
	assert_eq((_of_type(r.events, UnitRevivedEvent)[0] as UnitRevivedEvent).anchor, Vector2i(3, 0))


func test_no_free_spot_within_3_is_no_free_space_and_spends_nothing() -> void:
	var abilities: Array[AbilityDef] = [AbilityFixtures.resurrect()]
	# Only (1,0), (2,0) and (7,0), (8,0) are open; (7,0) is 6 tiles from the corpse.
	var state := BattleBuilder.new().map(["W..WWWW.."]) \
		.unit(1, Vector2i(1, 0)).with_stats({StatIds.SPEED: 5}) \
		.unit(1, Vector2i(2, 0)).with_stats({StatIds.SPEED: 3}) \
		.unit(2, Vector2i(8, 0)).with_stats({StatIds.SPEED: 1}) \
		.unit(1, Vector2i(7, 0)).with_stats({StatIds.SPEED: 2}) \
		.commander(1, {CommanderStatIds.SPEED: 10, CommanderStatIds.MAX_TACTICS_POINTS: 30}, abilities) \
		.build()
	services.engine.start_battle(state)
	_kill(state, 1)
	state.move_unit(state.unit(4), Vector2i(1, 0))
	var before := _snapshot(state)
	var r := _resurrect(state, 1)
	assert_eq(r.code, Code.NO_FREE_SPACE, r.message)
	assert_eq(r.events.size(), 0)
	assert_eq(_snapshot(state), before, "a rejected Resurrect changes nothing")
	assert_eq(services.abilities.preview(state, UseAbilityOrder.new(state.commander_of(1).id, &"resurrect",
		AbilityTarget.unit(1))).result.code, Code.NO_FREE_SPACE, "the preview agrees")


func test_a_revived_stack_acts_from_the_next_round() -> void:
	var state := _battle()
	var cid := state.commander_of(1).id
	assert_eq(state.turns.order, [cid, 1, 2, 4, 3] as Array[int])
	_kill(state, 1)
	assert_true(_resurrect(state, 1).is_ok())
	assert_eq(state.turns.active_id(), 2, "unit 1's later slot this round is dropped")
	assert_eq(state.turns.remaining(), [2, 4, 3] as Array[int])
	assert_true(_end_turn(state).is_ok())
	assert_true(_end_turn(state).is_ok())
	assert_true(_end_turn(state).is_ok())
	assert_eq(state.turns.round_number, 2)
	assert_eq(state.turns.order, [cid, 1, 2, 4, 3] as Array[int], "it is in next round's order")


func test_an_allys_corpse_is_an_invalid_target_and_spends_nothing() -> void:
	var abilities: Array[AbilityDef] = [AbilityFixtures.resurrect()]
	var state := BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 5}) \
		.unit(3, Vector2i(0, 1)).with_stats({StatIds.SPEED: 4}) \
		.unit(3, Vector2i(1, 1)).with_stats({StatIds.SPEED: 3}) \
		.unit(2, Vector2i(7, 0)).with_stats({StatIds.SPEED: 1}) \
		.alliance([1, 3]) \
		.commander(1, {CommanderStatIds.SPEED: 10, CommanderStatIds.MAX_TACTICS_POINTS: 30}, abilities) \
		.build()
	services.engine.start_battle(state)
	_kill(state, 2)
	var before := _snapshot(state)
	var r := _resurrect(state, 2)
	assert_eq(r.code, Code.INVALID_TARGET, r.message)
	assert_eq(_snapshot(state), before)


func test_targeting_without_allow_corpses_does_not_see_corpses() -> void:
	var state := _battle()
	_kill(state, 1)
	var r := services.engine.submit(state,
		UseAbilityOrder.new(state.commander_of(1).id, &"rally", AbilityTarget.unit(1)))
	assert_eq(r.code, Code.UNKNOWN_TARGET, r.message)


func test_the_preview_shows_where_a_corpse_returns() -> void:
	var state := _battle()
	_kill(state, 1)
	state.move_unit(state.unit(4), Vector2i(2, 1))
	var p := services.abilities.preview(state,
		UseAbilityOrder.new(state.commander_of(1).id, &"resurrect", AbilityTarget.unit(1)))
	assert_true(p.result.is_ok(), p.result.message)
	assert_eq(p.affected_ids, [1] as Array[int])
	assert_eq(p.area_cells, [Vector2i(3, 0)] as Array[Vector2i])
	assert_not_null(state.corpse(1), "previewing changes nothing")


# --- Pieces -------------------------------------------------------------------------------------------

func test_drop_pending_removes_the_actor_from_the_rest_of_the_round_only() -> void:
	var turns := TurnState.new(PackedInt32Array([1, 2]))
	turns.start_round(1, [1, 2, 3, 1, 4, 1] as Array[int])
	turns.begin_turn(1)
	turns.drop_pending(1)
	assert_eq(turns.order, [1, 2, 3, 4] as Array[int], "the slot already used stays; later ones go")
	assert_eq(turns.active_id(), 2)


## Dropping one of this turn's extra turns un-counts it, so a later grant still goes right after the extra
## turns left; dropping a normal later slot does not.
func test_drop_pending_of_an_extra_turn_keeps_later_grants_in_order() -> void:
	var turns := TurnState.new(PackedInt32Array([1, 2]))
	turns.start_round(1, [1, 2, 3, 5] as Array[int])
	turns.begin_turn(0)
	turns.grant_extra_turn(5)
	turns.grant_extra_turn(6)
	assert_eq(turns.order, [1, 5, 6, 2, 3, 5] as Array[int], "setup: two extra turns after the active one")
	turns.drop_pending(5)
	assert_eq(turns.order, [1, 6, 2, 3] as Array[int], "the extra turn and the normal slot of 5 both go")
	assert_eq(turns.extra_turns_granted(), 1, "one extra turn of this turn is left")
	turns.grant_extra_turn(7)
	assert_eq(turns.order, [1, 6, 7, 2, 3] as Array[int], "the next grant goes right after the remaining one")


func test_free_anchor_near_picks_the_smallest_distance_then_y_then_x() -> void:
	var state := _battle()
	_kill(state, 1)
	var corpse := state.corpse(1)
	assert_eq(state.free_anchor_near(corpse, 3), Vector2i(2, 1), "its own anchor when free")
	state.move_unit(state.unit(4), Vector2i(2, 1))
	assert_eq(state.free_anchor_near(corpse, 3), Vector2i(3, 0))
	assert_eq(state.free_anchor_near(corpse, 0), Reachability.NO_ANCHOR, "nothing within distance 0")


func test_unit_revived_round_trips() -> void:
	var codec := BattleEventCodec.create_default()
	var e := UnitRevivedEvent.new(7, Vector2i(3, 4), 5, 6)
	var r := codec.decode(JSON.parse_string(JSON.stringify(e.to_dict())))
	assert_true(r.is_ok(), str(r.errors))
	var back := r.value as UnitRevivedEvent
	assert_eq([back.unit_id, back.anchor, back.count, back.top_hp], [7, Vector2i(3, 4), 5, 6])
