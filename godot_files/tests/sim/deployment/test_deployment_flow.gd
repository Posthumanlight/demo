extends GutTest
## The deployment phase ("turn 0") through BattleEngine (docs/design/deployment.md): it opens at battle start when
## the scenario has deploy zones, sides deploy in ascending order, and the last Ready starts the battle.

const Code = OrderResult.Code

var services: BattleServices


func before_all() -> void:
	services = BattleServices.create_default()


## 8x3 map; side 1's zone is x 0..2, side 2's is x 5..7. Site S at (2, 1) inside side 1's zone.
## Unit 1 (side 1, fast) at (0, 0); unit 2 (side 2, slow) at (7, 2).
func _builder(with_zones := true) -> BattleBuilder:
	var b := BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0), 1, 10).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(7, 2)).with_stats({StatIds.SPEED: 1}) \
		.site(&"S", Vector2i(2, 1), "Site S")
	if with_zones:
		var west: Array = []
		var east: Array = []
		for y in 3:
			for x in 3:
				west.append(Vector2i(x, y))
				east.append(Vector2i(x + 5, y))
		b.deploy_zone([1], west).deploy_zone([2], east)
	return b


func _started(with_zones := true) -> BattleState:
	var state := _builder(with_zones).build()
	services.engine.start_battle(state)
	return state


func _types(events: Array[BattleEvent]) -> Array[StringName]:
	var out: Array[StringName] = []
	for e in events:
		out.append(e.event_type())
	return out


func _submit_ok(state: BattleState, order: BattleOrder) -> Array[BattleEvent]:
	var r := services.engine.submit(state, order)
	assert_true(r.is_ok(), "%s: %s" % [order.order_type(), r.message])
	return r.events


func test_no_zones_starts_round_1_as_before() -> void:
	var state := _builder(false).build()
	var events := services.engine.start_battle(state)
	assert_eq(events[0].event_type(), BattleStartedEvent.TYPE)
	assert_eq(state.turns.round_number, 1)
	assert_false(state.deployment.is_open())


func test_start_with_zones_opens_turn_0_for_side_1() -> void:
	var state := _builder().build()
	var events := services.engine.start_battle(state)
	assert_eq(_types(events), [DeploymentTurnStartedEvent.TYPE])
	assert_eq((events[0] as DeploymentTurnStartedEvent).side, 1)
	assert_false(state.turns.has_started())
	assert_true(state.deployment.is_open())
	assert_eq(state.deployment.current_side(), 1)


func test_start_battle_twice_during_turn_0_returns_nothing() -> void:
	var state := _started()
	assert_eq(services.engine.start_battle(state), [])
	assert_eq(state.deployment.current_side(), 1)


func test_battle_orders_rejected_during_turn_0() -> void:
	var state := _started()
	assert_eq(services.engine.submit(state, MoveOrder.new(1, [Vector2i(1, 0)])).code, Code.BATTLE_NOT_STARTED)
	assert_eq(services.engine.submit(state, EndTurnOrder.new(1)).code, Code.BATTLE_NOT_STARTED)
	assert_eq(state.unit(1).anchor, Vector2i(0, 0))


func test_side_2_cannot_redeploy_during_side_1() -> void:
	var state := _started()
	assert_eq(services.engine.submit(state, RedeployOrder.new(2, Vector2i(6, 2))).code, Code.NOT_DEPLOYING_SIDE)
	assert_eq(services.engine.submit(state, ConfirmDeploymentOrder.new(2)).code, Code.NOT_DEPLOYING_SIDE)


func test_redeploy_does_not_capture_site() -> void:
	var state := _started()
	var events := _submit_ok(state, RedeployOrder.new(1, Vector2i(2, 1)))
	assert_eq(_types(events), [UnitRedeployedEvent.TYPE])
	assert_eq(state.objectives.owner_side(&"S"), 0, "nobody owns S during turn 0")


func test_confirm_side_1_hands_turn_0_to_side_2() -> void:
	var state := _started()
	var events := _submit_ok(state, ConfirmDeploymentOrder.new(1))
	assert_eq(_types(events), [DeploymentConfirmedEvent.TYPE, DeploymentTurnStartedEvent.TYPE])
	assert_eq((events[1] as DeploymentTurnStartedEvent).side, 2)
	assert_eq(state.deployment.current_side(), 2)
	assert_eq(services.engine.submit(state, RedeployOrder.new(1, Vector2i(1, 1))).code, Code.NOT_DEPLOYING_SIDE)
	assert_false(state.turns.has_started())


func test_last_confirm_starts_battle_with_final_positions() -> void:
	var state := _started()
	_submit_ok(state, RedeployOrder.new(1, Vector2i(2, 1)))
	_submit_ok(state, ConfirmDeploymentOrder.new(1))
	var events := _submit_ok(state, ConfirmDeploymentOrder.new(2))
	var types := _types(events)
	assert_eq(types[0], DeploymentConfirmedEvent.TYPE)
	var started := types.find(BattleStartedEvent.TYPE)
	var captured := types.find(SiteCapturedEvent.TYPE)
	var round_started := types.find(RoundStartedEvent.TYPE)
	var turn_started := types.find(TurnStartedEvent.TYPE)
	assert_true(0 < started and started < captured and captured < round_started and round_started < turn_started,
		"order: confirmed, battle_started, site_captured, round_started, turn_started: %s" % [types])
	assert_eq((events[captured] as SiteCapturedEvent).unit_id, 1, "captured under the redeployed position")
	assert_eq(state.objectives.owner_side(&"S"), 1)
	assert_eq(state.turns.round_number, 1)
	assert_eq(state.turns.active_id(), 1)
	assert_true(state.deployment.is_finished())


func test_redeploy_after_turn_0_rejected() -> void:
	var state := _started()
	_submit_ok(state, ConfirmDeploymentOrder.new(1))
	_submit_ok(state, ConfirmDeploymentOrder.new(2))
	assert_eq(services.engine.submit(state, RedeployOrder.new(1, Vector2i(1, 0))).code, Code.NOT_DEPLOYING)
	assert_eq(services.engine.submit(state, ConfirmDeploymentOrder.new(1)).code, Code.NOT_DEPLOYING)


## Replays the same order log twice from the same seed (CLAUDE.md, determinism rules).
func test_replay_is_deterministic() -> void:
	var a := _replay()
	var b := _replay()
	assert_eq(a, b)
	assert_eq(a["anchors"], [Vector2i(4, 1), Vector2i(5, 1)])


func _replay() -> Dictionary:
	var state := _started()
	var log: Array = [
		RedeployOrder.new(1, Vector2i(2, 1)),
		ConfirmDeploymentOrder.new(1),
		RedeployOrder.new(2, Vector2i(5, 1)),
		ConfirmDeploymentOrder.new(2),
		MoveOrder.new(1, [Vector2i(3, 1), Vector2i(4, 1)]),
		AttackOrder.new(1, 2),
	]
	for order: BattleOrder in log:
		_submit_ok(state, order)
	return {
		"anchors": [state.unit(1).anchor, state.unit(2).anchor],
		"round": state.turns.round_number,
		"active": state.turns.active_id(),
		"hp": [state.unit(1).health.count, state.unit(1).health.top_hp, state.unit(2).health.count, state.unit(2).health.top_hp],
	}
