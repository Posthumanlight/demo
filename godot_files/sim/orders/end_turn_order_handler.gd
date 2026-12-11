class_name EndTurnOrderHandler
extends BattleOrderHandler
## Ending the turn has no effect of its own: its cost (ends_turn) makes BattleEngine end the turn.

const Code = OrderResult.Code


func validate(state: BattleState, order: BattleOrder) -> OrderResult:
	var end := order as EndTurnOrder
	if state.unit(end.unit_id) == null:
		return OrderResult.fail(Code.UNKNOWN_UNIT, "no unit %d" % end.unit_id)
	return OrderResult.ok()


func apply(state: BattleState, order: BattleOrder) -> OrderResult:
	return validate(state, order)


func turn_cost(_state: BattleState, _order: BattleOrder) -> TurnCost:
	return TurnCost.new(false, false, true)
