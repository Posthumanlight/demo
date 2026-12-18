extends GutTest
## The deployment phase's bookkeeping (docs/design/deployment.md).


func test_scenario_without_zones_has_no_pending_deployment() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 0)).build()
	assert_false(state.deployment.has_zones())
	assert_false(state.deployment.is_pending())
	assert_false(state.deployment.is_open())


func test_zones_are_kept_per_side() -> void:
	var state := BattleBuilder.new().map(["....."]) \
		.unit(1, Vector2i(0, 0)).unit(2, Vector2i(1, 0)).unit(3, Vector2i(4, 0)) \
		.alliance([1, 2]) \
		.deploy_zone([1, 2], [Vector2i(0, 0), Vector2i(1, 0)]) \
		.deploy_zone([3], [Vector2i(3, 0), Vector2i(4, 0)]).build()
	var deployment := state.deployment
	assert_true(deployment.has_zones())
	assert_true(deployment.is_pending())
	assert_eq(deployment.zone_for(2), deployment.zone_for(1))
	assert_eq(deployment.zone_for(3).cells, [Vector2i(3, 0), Vector2i(4, 0)])
	assert_null(deployment.zone_for(4))
	assert_eq(deployment.current_side(), 0, "no side deploys before the phase opens")


func test_open_advance_finish() -> void:
	var cells: Array[Vector2i] = [Vector2i(0, 0)]
	var zones: Array[DeployZone] = [DeployZone.create(PackedInt32Array([1, 3]), cells)]
	var deployment := BattleDeployment.from_zones(zones)
	deployment.open(PackedInt32Array([1, 3]))
	assert_true(deployment.is_open())
	assert_false(deployment.is_pending())
	assert_eq(deployment.sides(), PackedInt32Array([1, 3]))
	assert_eq(deployment.current_side(), 1)
	assert_false(deployment.is_ready(1))
	deployment.mark_ready(1)
	assert_true(deployment.is_ready(1))
	assert_eq(deployment.advance(), 3)
	assert_eq(deployment.current_side(), 3)
	deployment.mark_ready(3)
	assert_eq(deployment.advance(), 0)
	assert_true(deployment.is_finished())
	assert_false(deployment.is_open())
	assert_eq(deployment.current_side(), 0)
