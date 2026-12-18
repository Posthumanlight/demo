class_name ConfirmDeploymentHandler
extends BattleOrderHandler
## Marks the deploying side Ready; TurnSequencer then hands deployment to the next side or starts the battle.


func phase() -> StringName:
	return OrderPhase.DEPLOYMENT


func validate(state: BattleState, order: BattleOrder) -> OrderResult:
	return DeploymentRules.check_side(state, (order as ConfirmDeploymentOrder).side)


func apply(state: BattleState, order: BattleOrder) -> OrderResult:
	var check := validate(state, order)
	if not check.is_ok():
		return check
	var side := (order as ConfirmDeploymentOrder).side
	state.deployment.mark_ready(side)
	var events: Array[BattleEvent] = [DeploymentConfirmedEvent.new(side)]
	return OrderResult.ok(events)
