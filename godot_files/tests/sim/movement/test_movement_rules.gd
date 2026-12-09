extends GutTest
## Each concrete rule in isolation (docs/design/combat-map.md §6).

const B := MovementRule.BLOCKED


func _ctx(rows: Array, extra: Callable = func(_b: BattleBuilder) -> void: pass) -> MoveContext:
	var b := BattleBuilder.new().map(rows).unit(1, Vector2i(0, 0))
	extra.call(b)
	var state := b.build()
	return MoveContext.new(state, state.unit(1))


func test_bounds_rule_blocks_leaving_the_board() -> void:
	var ctx := _ctx([".."])
	var rule := BoundsRule.new()
	assert_eq(rule.step_cost(ctx, Vector2i(0, 0), Vector2i(-1, 0), 2), B)
	assert_eq(rule.step_cost(ctx, Vector2i(0, 0), Vector2i(1, 0), 2), 2)
	assert_false(rule.can_stop(ctx, Vector2i(2, 0)))


func test_terrain_passable_rule_blocks_impassable_entered_cells() -> void:
	var ctx := _ctx([".W~"])
	var rule := TerrainPassableRule.new()
	assert_eq(rule.step_cost(ctx, Vector2i(0, 0), Vector2i(1, 0), 2), B)
	assert_eq(rule.step_cost(ctx, Vector2i(1, 0), Vector2i(2, 0), 2), B)


func test_terrain_cost_rule_multiplies_by_entered_terrain() -> void:
	var ctx := _ctx([".,."])
	var rule := TerrainCostRule.new()
	assert_eq(rule.step_cost(ctx, Vector2i(0, 0), Vector2i(1, 0), 2), 4)
	assert_eq(rule.step_cost(ctx, Vector2i(1, 0), Vector2i(2, 0), 2), 2, "leaving rough is free")


func test_terrain_cost_rule_uses_worst_entered_cell_for_2x2() -> void:
	var b := BattleBuilder.new().map(["...", "..,"]).unit(1, Vector2i(0, 0), 2)
	var state := b.build()
	var ctx := MoveContext.new(state, state.unit(1))
	assert_eq(TerrainCostRule.new().step_cost(ctx, Vector2i(0, 0), Vector2i(1, 0), 2), 4)


func test_unit_blocking_rule_blocks_enemies_only() -> void:
	var ctx := _ctx(["...."], func(b: BattleBuilder) -> void:
		b.unit(1, Vector2i(1, 0)).unit(2, Vector2i(3, 0)))
	var rule := UnitBlockingRule.new()
	assert_eq(rule.step_cost(ctx, Vector2i(0, 0), Vector2i(1, 0), 2), 2, "friendly: pass")
	assert_eq(rule.step_cost(ctx, Vector2i(2, 0), Vector2i(3, 0), 2), B, "hostile: blocked")


func test_unit_blocking_rule_treats_allied_sides_as_friendly() -> void:
	var ctx := _ctx([".."], func(b: BattleBuilder) -> void:
		b.unit(2, Vector2i(1, 0)).alliance([1, 2]))
	assert_eq(UnitBlockingRule.new().step_cost(ctx, Vector2i(0, 0), Vector2i(1, 0), 2), 2)


func test_free_landing_rule_requires_empty_passable_footprint() -> void:
	var ctx := _ctx(["..~."], func(b: BattleBuilder) -> void:
		b.unit(1, Vector2i(1, 0)))
	var rule := FreeLandingRule.new()
	assert_false(rule.can_stop(ctx, Vector2i(1, 0)), "occupied by ally")
	assert_false(rule.can_stop(ctx, Vector2i(2, 0)), "water")
	assert_true(rule.can_stop(ctx, Vector2i(3, 0)))
	assert_true(rule.can_stop(ctx, Vector2i(0, 0)), "own cell is not 'another unit'")


func test_no_corner_cutting_rule_blocks_diagonal_past_a_wall() -> void:
	var ctx := _ctx([".W", ".."])
	var rule := NoCornerCuttingRule.new(MovementRulesFactory.transit_rules())
	assert_eq(rule.step_cost(ctx, Vector2i(0, 0), Vector2i(1, 1), 3), B)


func test_no_corner_cutting_rule_ignores_orthogonal_steps() -> void:
	var ctx := _ctx([".W", ".."])
	var rule := NoCornerCuttingRule.new(MovementRulesFactory.transit_rules())
	assert_eq(rule.step_cost(ctx, Vector2i(0, 0), Vector2i(0, 1), 2), 2)


func test_rule_set_short_circuits_on_blocked() -> void:
	var set := MovementRuleSet.new([BoundsRule.new(), TerrainCostRule.new()])
	var ctx := _ctx([".."])
	assert_eq(set.cost_of_step(ctx, Vector2i(0, 0), Vector2i(-1, 0)), B)
	assert_eq(set.cost_of_step(ctx, Vector2i(0, 0), Vector2i(1, 0)), 2)
