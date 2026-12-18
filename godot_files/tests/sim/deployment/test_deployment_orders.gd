extends GutTest
## The deployment orders through the bare dispatcher (docs/design/deployment.md); the phase flow is in
## test_deployment_flow.gd.

const Code = OrderResult.Code

var services: BattleServices


func before_all() -> void:
	services = BattleServices.create_default()


## 6x3 map; side 1's zone is x 0..1, side 2's x 4..5. Unit 1 (side 1) at (0, 0), unit 2 (side 2) at (5, 0).
func _state() -> BattleState:
	var west: Array = []
	var east: Array = []
	for y in 3:
		for x in 2:
			west.append(Vector2i(x, y))
			east.append(Vector2i(x + 4, y))
	var state := BattleBuilder.new().map(["......", "......", "......"]) \
		.unit(1, Vector2i(0, 0)).unit(2, Vector2i(5, 0)) \
		.deploy_zone([1], west).deploy_zone([2], east).build()
	state.deployment.open(PackedInt32Array([1, 2]))
	return state


func _json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


func test_redeploy_moves_unit_and_occupancy() -> void:
	var state := _state()
	var result := services.processor.process(state, RedeployOrder.new(1, Vector2i(1, 2)))
	assert_true(result.is_ok(), result.message)
	assert_eq(state.unit(1).anchor, Vector2i(1, 2))
	assert_eq(state.occupancy.unit_at(Vector2i(0, 0)), OccupancyMap.EMPTY)
	assert_eq(state.occupancy.unit_at(Vector2i(1, 2)), 1)
	assert_eq(result.events.size(), 1)
	var moved := result.events[0] as UnitRedeployedEvent
	assert_not_null(moved)
	assert_eq(moved.unit_id, 1)
	assert_eq(moved.from, Vector2i(0, 0))
	assert_eq(moved.to, Vector2i(1, 2))
	assert_eq(moved.source_unit_id(), 1)


func test_rejected_redeploy_leaves_state_untouched() -> void:
	var state := _state()
	var result := services.processor.process(state, RedeployOrder.new(1, Vector2i(2, 0)))
	assert_eq(result.code, Code.OUTSIDE_DEPLOY_ZONE)
	assert_eq(state.unit(1).anchor, Vector2i(0, 0))
	assert_eq(state.occupancy.unit_at(Vector2i(0, 0)), 1)


func test_confirm_marks_ready() -> void:
	var state := _state()
	var result := services.processor.process(state, ConfirmDeploymentOrder.new(1))
	assert_true(result.is_ok(), result.message)
	assert_true(state.deployment.is_ready(1))
	assert_eq(result.events.size(), 1)
	assert_eq((result.events[0] as DeploymentConfirmedEvent).side, 1)


func test_confirm_for_a_side_not_deploying_rejected() -> void:
	var state := _state()
	assert_eq(services.processor.process(state, ConfirmDeploymentOrder.new(2)).code, Code.NOT_DEPLOYING_SIDE)
	assert_false(state.deployment.is_ready(2))


func test_deployment_orders_cost_nothing() -> void:
	var state := _state()
	var cost := services.processor.turn_cost(state, RedeployOrder.new(1, Vector2i(1, 0)))
	assert_false(cost.uses_move or cost.uses_action or cost.ends_turn)


func test_phase_of_deployment_orders_is_deployment() -> void:
	assert_eq(services.processor.phase_of(RedeployOrder.new(1, Vector2i.ZERO)), OrderPhase.DEPLOYMENT)
	assert_eq(services.processor.phase_of(ConfirmDeploymentOrder.new(1)), OrderPhase.DEPLOYMENT)


func test_phase_of_move_is_battle() -> void:
	assert_eq(services.processor.phase_of(MoveOrder.new(1, [Vector2i(1, 0)])), OrderPhase.BATTLE)
	assert_eq(services.processor.phase_of(EndTurnOrder.new(1)), OrderPhase.BATTLE)


func test_orders_round_trip() -> void:
	var codec := BattleOrderCodec.create_default()
	var redeploy: RedeployOrder = codec.decode(_json(RedeployOrder.new(3, Vector2i(4, 5)).to_dict())).value
	assert_eq(redeploy.unit_id, 3)
	assert_eq(redeploy.anchor, Vector2i(4, 5))
	assert_eq(redeploy.actor_id(), 3)
	var confirm: ConfirmDeploymentOrder = codec.decode(_json(ConfirmDeploymentOrder.new(2).to_dict())).value
	assert_eq(confirm.side, 2)
	assert_eq(confirm.actor_id(), TurnState.NO_ACTOR)


func test_events_round_trip() -> void:
	var codec := BattleEventCodec.create_default()
	var moved: UnitRedeployedEvent = codec.decode(_json(
		UnitRedeployedEvent.new(3, Vector2i(1, 2), Vector2i(0, 4)).to_dict())).value
	assert_eq([moved.unit_id, moved.from, moved.to], [3, Vector2i(1, 2), Vector2i(0, 4)])
	var started: DeploymentTurnStartedEvent = codec.decode(_json(DeploymentTurnStartedEvent.new(2).to_dict())).value
	assert_eq(started.side, 2)
	var confirmed: DeploymentConfirmedEvent = codec.decode(_json(DeploymentConfirmedEvent.new(1).to_dict())).value
	assert_eq(confirmed.side, 1)
