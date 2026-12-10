extends GutTest


func test_direction_order_is_n_ne_e_se_s_sw_w_nw() -> void:
	assert_eq(GridMath.DIRECTIONS, [
		Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
		Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)])


func test_orthogonal_step_costs_2_and_diagonal_costs_3() -> void:
	assert_eq(GridMath.step_base_cost(Vector2i(1, 0)), 2)
	assert_eq(GridMath.step_base_cost(Vector2i(0, -1)), 2)
	assert_eq(GridMath.step_base_cost(Vector2i(1, 1)), 3)
	assert_eq(GridMath.step_base_cost(Vector2i(-1, 1)), 3)


func test_is_step_accepts_only_the_8_neighbours() -> void:
	for dir in GridMath.DIRECTIONS:
		assert_true(GridMath.is_step(dir), str(dir))
	assert_false(GridMath.is_step(Vector2i.ZERO))
	assert_false(GridMath.is_step(Vector2i(2, 0)))
	assert_false(GridMath.is_step(Vector2i(1, -2)))


func test_budget_is_two_cost_units_per_tile() -> void:
	assert_eq(GridMath.tiles_to_budget(5), 10)
	assert_eq(GridMath.tiles_to_budget(0), 0)


func test_distance_matches_the_design_table() -> void:
	# attacks-and-damage.md §2: a diagonal counts as 1.5, rounded down.
	assert_eq(GridMath.distance(Vector2i(1, 0)), 1)
	assert_eq(GridMath.distance(Vector2i(1, 1)), 1)
	assert_eq(GridMath.distance(Vector2i(2, 0)), 2)
	assert_eq(GridMath.distance(Vector2i(2, 1)), 2)
	assert_eq(GridMath.distance(Vector2i(2, 2)), 3)
	assert_eq(GridMath.distance(Vector2i(4, 3)), 5)


func test_distance_ignores_direction() -> void:
	assert_eq(GridMath.distance(Vector2i(-4, 3)), 5)
	assert_eq(GridMath.distance(Vector2i(3, -4)), 5)
	assert_eq(GridMath.distance(Vector2i.ZERO), 0)