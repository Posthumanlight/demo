class_name MoveOrderHandler
extends BattleOrderHandler
## Authoritative validation of move orders: replays the submitted path step by
## step against the unit's MovementRuleSet (docs/design/combat-map.md §10).

const Code = OrderResult.Code

var _rules_factory: MovementRulesFactory


func _init(rules_factory: MovementRulesFactory) -> void:
	_rules_factory = rules_factory


func validate(state: BattleState, order: BattleOrder) -> OrderResult:
	var move := order as MoveOrder
	var unit := state.unit(move.unit_id)
	if unit == null:
		return OrderResult.fail(Code.UNKNOWN_UNIT, "no unit %d" % move.unit_id)
	if move.path.is_empty():
		return OrderResult.fail(Code.EMPTY_PATH, "path has no steps")
	var rules := _rules_factory.for_unit(unit)
	if rules == null:
		return OrderResult.fail(Code.UNKNOWN_MOVEMENT_MODE, "unit %d has unknown movement mode '%s'" % [unit.id, unit.movement_mode()])

	var ctx := MoveContext.new(state, unit)
	var budget := unit.move_budget()
	var spent := 0
	var previous := unit.anchor
	for i in move.path.size():
		var step := move.path[i]
		if i > 0 and rules.ends_movement(ctx, previous):
			return OrderResult.fail(Code.MOVEMENT_ENDED, "movement must end at %s" % previous)
		if not GridMath.is_step(step - previous):
			return OrderResult.fail(Code.NOT_ADJACENT, "%s is not adjacent to %s" % [step, previous])
		var cost := rules.cost_of_step(ctx, previous, step)
		if cost == MovementRule.BLOCKED:
			return OrderResult.fail(Code.BLOCKED, "step %s -> %s is blocked" % [previous, step])
		spent += cost
		if spent > budget:
			return OrderResult.fail(Code.OVER_BUDGET, "path costs more than budget %d" % budget)
		previous = step
	if not rules.can_stop(ctx, previous):
		return OrderResult.fail(Code.CANNOT_STOP, "cannot stop at %s" % previous)
	return OrderResult.ok()


## A move uses the turn's one move (turn-order-and-actions.md §3).
func turn_cost(_state: BattleState, _order: BattleOrder) -> TurnCost:
	return TurnCost.new(true, false, false)


func apply(state: BattleState, order: BattleOrder) -> OrderResult:
	var result := validate(state, order)
	if not result.is_ok():
		return result
	var move := order as MoveOrder
	var unit := state.unit(move.unit_id)
	var from := unit.anchor
	state.move_unit(unit, move.path.back())
	return OrderResult.ok([UnitMovedEvent.new(unit.id, from, move.path)])
