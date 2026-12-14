extends GutTest
## Turn bookkeeping: who is active and what its turn has used (turn-order-and-actions.md §3).

const Code = OrderResult.Code

var turns: TurnState


func before_each() -> void:
	turns = TurnState.new(PackedInt32Array([1, 2]))
	var order: Array[int] = [4, 7, 2]
	turns.start_round(1, order)
	turns.begin_turn(0)


func test_not_started_has_no_active_actor() -> void:
	var fresh := TurnState.new(PackedInt32Array([1, 2]))
	assert_false(fresh.has_started())
	assert_eq(fresh.active_id(), TurnState.NO_ACTOR)
	assert_false(fresh.is_active(TurnState.NO_ACTOR))


func test_active_actor_and_remaining_order() -> void:
	assert_true(turns.has_started())
	assert_eq(turns.active_id(), 4)
	assert_true(turns.is_active(4))
	assert_false(turns.is_active(7))
	turns.begin_turn(1)
	assert_eq(turns.remaining(), [7, 2])


func test_one_move_per_turn() -> void:
	var move := TurnCost.new(true, false, false)
	assert_true(turns.check_affordable(move).is_ok())
	turns.pay(move)
	assert_false(turns.can_move())
	assert_true(turns.can_act(), "moving doesn't use the action")
	assert_eq(turns.check_affordable(move).code, Code.MOVE_USED)


func test_one_action_per_turn() -> void:
	var action := TurnCost.new(false, true, false)
	turns.pay(action)
	assert_false(turns.can_act())
	assert_true(turns.can_move(), "acting doesn't use the move")
	assert_eq(turns.check_affordable(action).code, Code.ACTION_USED)


func test_ending_the_turn_uses_everything() -> void:
	turns.pay(TurnCost.new(false, false, true))
	assert_true(turns.ended)
	assert_false(turns.can_move())
	assert_false(turns.can_act())


func test_a_free_order_is_always_affordable() -> void:
	turns.pay(TurnCost.new(true, true, false))
	assert_true(turns.check_affordable(TurnCost.new()).is_ok())


func test_begin_turn_resets_the_flags() -> void:
	turns.pay(TurnCost.new(true, true, true))
	turns.begin_turn(1)
	assert_eq(turns.active_id(), 7)
	assert_true(turns.can_move())
	assert_true(turns.can_act())
	assert_false(turns.ended)


func test_two_actions_allow_two_action_orders() -> void:
	turns.begin_turn(0, 2)
	var action := TurnCost.new(false, true, false)
	assert_eq(turns.actions_allowed, 2)
	turns.pay(action)
	assert_true(turns.can_act(), "one action left")
	assert_true(turns.check_affordable(action).is_ok())
	turns.pay(action)
	assert_false(turns.can_act())
	assert_eq(turns.actions_used, 2)
	assert_eq(turns.check_affordable(action).code, Code.ACTION_USED)


func test_extra_turns_run_in_the_order_granted() -> void:
	turns.grant_extra_turn(9)
	turns.grant_extra_turn(8)
	assert_eq(turns.order, [4, 9, 8, 7, 2] as Array[int])
	assert_eq(turns.extra_turns_granted(), 2)
	turns.begin_turn(1)
	assert_eq(turns.extra_turns_granted(), 0, "a new turn starts with none granted")


func test_default_is_one_action() -> void:
	assert_eq(turns.actions_allowed, 1)
	turns.pay(TurnCost.new(false, true, false))
	assert_eq(turns.check_affordable(TurnCost.new(false, true, false)).code, Code.ACTION_USED)
