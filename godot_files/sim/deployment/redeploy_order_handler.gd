class_name RedeployOrderHandler
extends BattleOrderHandler
## Moves a unit inside its deploy zone (DeploymentRules.check_redeploy). It is not a move: it emits
## unit_redeployed, not unit_moved, so it captures no site and fires no movement triggers.


func phase() -> StringName:
	return OrderPhase.DEPLOYMENT


func validate(state: BattleState, order: BattleOrder) -> OrderResult:
	var redeploy := order as RedeployOrder
	return DeploymentRules.check_redeploy(state, redeploy.unit_id, redeploy.anchor)


func apply(state: BattleState, order: BattleOrder) -> OrderResult:
	var check := validate(state, order)
	if not check.is_ok():
		return check
	var redeploy := order as RedeployOrder
	var unit := state.unit(redeploy.unit_id)
	var from := unit.anchor
	state.move_unit(unit, redeploy.anchor)
	var events: Array[BattleEvent] = [UnitRedeployedEvent.new(unit.id, from, redeploy.anchor)]
	return OrderResult.ok(events)
