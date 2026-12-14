extends GutTest
## Grant extra turn (Rally, abilities.md §6, turn-order-and-actions.md §1.2): a friendly unit takes a full
## turn right after the current one; several run in the order granted; a unit that dies first is skipped.

const Code = OrderResult.Code

var services: BattleServices


func before_each() -> void:
	services = BattleServices.create_default()


## Commander (side 1, speed 10, TP 30, `actions` per turn) acts first; then unit 1 (speed 5), unit 2 (speed 3) of
## side 1, and unit 3 of side 2 (speed 1).
func _battle(actions: int = 1) -> BattleState:
	var abilities: Array[AbilityDef] = [AbilityFixtures.rally()]
	var state := BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 5}) \
		.unit(1, Vector2i(0, 1)).with_stats({StatIds.SPEED: 3}) \
		.unit(2, Vector2i(6, 0)).with_stats({StatIds.SPEED: 1, StatIds.ATTACK: 10}) \
		.commander(1, {CommanderStatIds.SPEED: 10, CommanderStatIds.MAX_TACTICS_POINTS: 30, CommanderStatIds.ACTIONS_PER_TURN: actions}, abilities) \
		.build()
	services.engine.start_battle(state)
	return state


func _rally(state: BattleState, unit_id: int) -> OrderResult:
	return services.engine.submit(state, UseAbilityOrder.new(state.commander_of(1).id, &"rally", AbilityTarget.unit(unit_id)))


func _end_turn(state: BattleState) -> OrderResult:
	return services.engine.submit(state, EndTurnOrder.new(state.turns.active_id()))


func test_rally_on_a_unit_that_already_acted_gives_it_a_full_turn_after_the_commander() -> void:
	var state := _battle()
	var cid := state.commander_of(1).id
	assert_eq(state.turns.order, [cid, 1, 2, 3] as Array[int], "round order")
	assert_eq(state.turns.active_id(), cid)
	assert_true(_end_turn(state).is_ok())
	assert_true(services.engine.submit(state, MoveOrder.new(1, [Vector2i(1, 0)])).is_ok())
	assert_true(_end_turn(state).is_ok())
	assert_eq(state.turns.active_id(), 2)
	# Commander's turn is over already; rally from a fresh round instead.
	assert_true(_end_turn(state).is_ok())
	assert_true(_end_turn(state).is_ok())
	assert_eq(state.turns.round_number, 2)
	assert_eq(state.turns.active_id(), cid)
	var r := _rally(state, 1)
	assert_true(r.is_ok(), r.message)
	var granted := r.events.filter(func(e: BattleEvent) -> bool: return e is ExtraTurnGrantedEvent)
	assert_eq(granted.size(), 1)
	assert_eq((granted[0] as ExtraTurnGrantedEvent).unit_id, 1)
	assert_eq(state.turns.remaining(), [cid, 1, 1, 2, 3] as Array[int], "the order bar shows the extra turn")
	assert_true(_end_turn(state).is_ok())
	assert_eq(state.turns.active_id(), 1, "the rallied unit acts right after the commander")
	assert_true(state.turns.can_move())
	assert_true(state.turns.can_act())
	assert_true(_end_turn(state).is_ok())
	assert_eq(state.turns.active_id(), 1, "then its normal slot")
	assert_true(_end_turn(state).is_ok())
	assert_eq(state.turns.active_id(), 2, "the round continues with the next scheduled unit")


func test_rally_on_a_unit_that_has_not_acted_yet_acts_now_and_in_its_slot() -> void:
	var state := _battle()
	var cid := state.commander_of(1).id
	assert_true(_rally(state, 2).is_ok())
	assert_eq(state.turns.remaining(), [cid, 2, 1, 2, 3] as Array[int])
	assert_true(_end_turn(state).is_ok())
	assert_eq(state.turns.active_id(), 2)
	assert_true(_end_turn(state).is_ok())
	assert_eq(state.turns.active_id(), 1)
	assert_true(_end_turn(state).is_ok())
	assert_eq(state.turns.active_id(), 2, "and again in its normal slot")


func test_two_rallies_run_in_the_order_granted() -> void:
	var state := _battle(2)
	var cid := state.commander_of(1).id
	assert_true(_rally(state, 2).is_ok())
	assert_true(_rally(state, 1).is_ok())
	assert_eq(state.turns.remaining(), [cid, 2, 1, 1, 2, 3] as Array[int])
	assert_true(_end_turn(state).is_ok())
	assert_eq(state.turns.active_id(), 2)
	assert_true(_end_turn(state).is_ok())
	assert_eq(state.turns.active_id(), 1)
	assert_true(_end_turn(state).is_ok())
	assert_eq(state.turns.active_id(), 1)


func test_a_rallied_unit_that_dies_before_its_extra_turn_is_skipped() -> void:
	var state := _battle()
	# Owned by unit 3: when the commander announces Rally, kills unit 1.
	TriggerFixtures.install(services, state,
		TriggerListener.new(&"trap", AbilityUsedEvent.TYPE, _KillUnit.new(1), 3))
	assert_true(_rally(state, 1).is_ok())
	assert_null(state.unit(1), "the trap killed the rallied unit")
	assert_true(_end_turn(state).is_ok())
	assert_eq(state.turns.active_id(), 2, "both of unit 1's turns are skipped")


func test_rally_uses_the_commanders_action_and_tp() -> void:
	var state := _battle()
	assert_true(_rally(state, 1).is_ok())
	assert_eq(state.turns.actions_used, 1)
	assert_eq(state.side_pool(1, CommanderStatIds.TACTICS_POINTS).current, 22)
	assert_eq(_rally(state, 2).code, Code.ACTION_USED, "one action per turn")
	assert_eq(state.turns.remaining().size(), 5, "the rejected Rally granted nothing")


func test_an_extra_turn_is_a_normal_turn() -> void:
	var state := _battle()
	assert_true(_rally(state, 1).is_ok())
	var r := _end_turn(state)
	var started := r.events.filter(func(e: BattleEvent) -> bool: return e is TurnStartedEvent)
	assert_eq((started[0] as TurnStartedEvent).actor_id, 1)


func test_the_event_round_trips() -> void:
	var codec := BattleEventCodec.create_default()
	var e := ExtraTurnGrantedEvent.new(7)
	var r := codec.decode(JSON.parse_string(JSON.stringify(e.to_dict())))
	assert_true(r.is_ok(), str(r.errors))
	assert_eq((r.value as ExtraTurnGrantedEvent).unit_id, 7)


class _KillUnit:
	extends TriggerAction

	var _id: int

	func _init(id: int) -> void:
		_id = id

	func run(state: BattleState, context: ConditionContext, services: TriggerServices) -> Array[BattleEvent]:
		var target := state.unit(_id)
		if target == null:
			return []
		var request := DamageRequest.new(context.self_holder, target)
		request.percent = 1_000_000
		request.ignores_defence = true
		return services.damage.deal(state, request)
