class_name EndTurnOrderHandler
extends BattleOrderHandler
## Ending the turn has no effect of its own: its cost (ends_turn) makes BattleEngine end the turn.
## Any actor in the battle may end its turn: a unit or a commander.

const Code = OrderResult.Code


func validate(state: BattleState, order: BattleOrder) -> OrderResult:
	var end := order as EndTurnOrder
	if state.actor(end.actor) == null:
		return OrderResult.fail(Code.UNKNOWN_UNIT, "no actor %d" % end.actor)
	return OrderResult.ok()


func apply(state: BattleState, order: BattleOrder) -> OrderResult:
	return validate(state, order)


func turn_cost(_state: BattleState, _order: BattleOrder) -> TurnCost:
	return TurnCost.new(false, false, true)
