extends GutTest
## DeploymentRules: the one definition of a legal redeploy (docs/design/deployment.md).

const Code = OrderResult.Code

## 8x4 map; side 1's zone is x 0..2 minus a high wall at (1, 3) (zones hold no impassable cells), side 2's is x 5..7.
## Unit 1: side 1, 2x2 at (0, 0). Unit 2: side 1, 1x1 at (2, 2). Unit 3: side 2, 1x1 at (6, 1).
func _state() -> BattleState:
	var west: Array = []
	var east: Array = []
	for y in 4:
		for x in 3:
			if Vector2i(x, y) != Vector2i(1, 3):
				west.append(Vector2i(x, y))
			east.append(Vector2i(x + 5, y))
	var state := BattleBuilder.new().map([
		"........",
		"........",
		"........",
		".W......",
	]).unit(1, Vector2i(0, 0), 2).unit(1, Vector2i(2, 2)).unit(2, Vector2i(6, 1)) \
		.deploy_zone([1], west).deploy_zone([2], east).build()
	state.deployment.open(PackedInt32Array([1, 2]))
	return state


func test_legal_redeploy_inside_zone_is_ok() -> void:
	var state := _state()
	assert_true(DeploymentRules.check_redeploy(state, 2, Vector2i(2, 0)).is_ok())


func test_outside_zone_rejected() -> void:
	var state := _state()
	assert_eq(DeploymentRules.check_redeploy(state, 2, Vector2i(3, 0)).code, Code.OUTSIDE_DEPLOY_ZONE)
	assert_eq(DeploymentRules.check_redeploy(state, 2, Vector2i(-1, 0)).code, Code.OUTSIDE_DEPLOY_ZONE)


func test_2x2_straddling_zone_edge_rejected() -> void:
	var state := _state()
	assert_eq(DeploymentRules.check_redeploy(state, 1, Vector2i(2, 0)).code, Code.OUTSIDE_DEPLOY_ZONE,
		"a 2x2 anchored on the zone's last column sticks out of the zone")


func test_occupied_rejected_but_own_cells_free() -> void:
	var state := _state()
	assert_true(DeploymentRules.check_redeploy(state, 1, Vector2i(0, 1)).is_ok(), "shift onto its own cells")
	assert_eq(DeploymentRules.check_redeploy(state, 1, Vector2i(1, 1)).code, Code.BLOCKED, "unit 2 is at (2, 2)")


func test_wall_cell_is_not_in_the_zone() -> void:
	var state := _state()
	assert_eq(DeploymentRules.check_redeploy(state, 2, Vector2i(1, 3)).code, Code.OUTSIDE_DEPLOY_ZONE)
	assert_eq(DeploymentRules.check_redeploy(state, 1, Vector2i(0, 2)).code, Code.OUTSIDE_DEPLOY_ZONE,
		"a 2x2 over the wall's cell")


func test_other_sides_unit_rejected() -> void:
	var state := _state()
	assert_eq(DeploymentRules.check_redeploy(state, 3, Vector2i(5, 0)).code, Code.NOT_DEPLOYING_SIDE)


func test_unknown_unit_rejected() -> void:
	assert_eq(DeploymentRules.check_redeploy(_state(), 99, Vector2i(0, 0)).code, Code.UNKNOWN_UNIT)


func test_not_open_rejected() -> void:
	var state := _state()
	state.deployment.finish()
	assert_eq(DeploymentRules.check_redeploy(state, 2, Vector2i(2, 0)).code, Code.NOT_DEPLOYING)
	assert_eq(DeploymentRules.check_side(state, 1).code, Code.NOT_DEPLOYING)


func test_check_side() -> void:
	var state := _state()
	assert_true(DeploymentRules.check_side(state, 1).is_ok())
	assert_eq(DeploymentRules.check_side(state, 2).code, Code.NOT_DEPLOYING_SIDE)


func test_legal_anchors_sorted_and_all_valid() -> void:
	var state := _state()
	var anchors := DeploymentRules.legal_anchors(state, 1, 1, 2)
	assert_false(anchors.is_empty())
	for i in anchors.size():
		assert_true(DeploymentRules.check_redeploy(state, 2, anchors[i]).is_ok(), "%s" % anchors[i])
		if i > 0:
			var a := anchors[i - 1]
			var b := anchors[i]
			assert_true(a.y < b.y or (a.y == b.y and a.x < b.x), "row-major order")
	assert_false(anchors.has(Vector2i(1, 3)), "the wall")
	assert_false(anchors.has(Vector2i(0, 0)), "unit 1 stands there")
	assert_true(anchors.has(Vector2i(2, 2)), "its own cell (ignored)")


func test_legal_anchors_for_2x2_stay_inside() -> void:
	var state := _state()
	for anchor in DeploymentRules.legal_anchors(state, 1, 2, 1):
		assert_true(state.deployment.zone_for(1).contains_footprint(anchor, 2), "%s" % anchor)


func test_anchor_covering_uses_the_cell_when_legal() -> void:
	var state := _state()
	assert_eq(DeploymentRules.anchor_covering(state, state.unit(2), Vector2i(2, 0)), Vector2i(2, 0))


func test_anchor_covering_picks_covering_anchor_for_2x2_at_edge() -> void:
	var state := _state()
	# Tapping the zone's last column (x = 2) at row 0: the 2x2 can't anchor there, but (1, 0) covers it.
	assert_eq(DeploymentRules.anchor_covering(state, state.unit(1), Vector2i(2, 0)), Vector2i(1, 0))


func test_anchor_covering_outside_zone_is_none() -> void:
	var state := _state()
	assert_eq(DeploymentRules.anchor_covering(state, state.unit(1), Vector2i(4, 0)), Reachability.NO_ANCHOR)


## Like battle mode (Reachability.best_stop_covering): a tap picks the covering anchor nearest the unit, so a 2x2
## can be nudged by one cell.
func test_anchor_covering_nudges_a_2x2_by_one_cell() -> void:
	var west: Array = []
	for y in 4:
		for x in 4:
			west.append(Vector2i(x, y))
	var state := BattleBuilder.new().map(["........", "........", "........", "........"]) \
		.unit(1, Vector2i(0, 0), 2).unit(2, Vector2i(7, 3)) \
		.deploy_zone([1], west).deploy_zone([2], [Vector2i(7, 3)]).build()
	state.deployment.open(PackedInt32Array([1, 2]))
	var big := state.unit(1)
	assert_eq(DeploymentRules.anchor_covering(state, big, Vector2i(2, 0)), Vector2i(1, 0), "one cell right")
	assert_eq(DeploymentRules.anchor_covering(state, big, Vector2i(0, 2)), Vector2i(0, 1), "one cell down")
	assert_eq(DeploymentRules.anchor_covering(state, big, Vector2i(3, 3)), Vector2i(2, 2), "nearest covering anchor")
