extends GutTest
## Line of sight (docs/design/attacks-and-damage.md §3). Unit 1 is always the shooter, unit 2 the target.
## Map legend: . open, w low wall (height 1), W high wall (height 2); letters are just open ground.


func _los(state: BattleState) -> bool:
	var shooter := state.unit(1)
	return LineOfSight.has_line(state, shooter, shooter.anchor, state.unit(2))


func _pair(rows: Array, shooter: Vector2i, target: Vector2i, shooter_size := 1, target_size := 1) -> BattleBuilder:
	return BattleBuilder.new().map(rows).unit(1, shooter, shooter_size).unit(2, target, target_size)


# --- The §3.2 diagram (1x1 shooter and target, height 1) ---

func test_open_ground_is_clear() -> void:
	assert_true(_los(_pair(["S...T"], Vector2i(0, 0), Vector2i(4, 0)).build()))


func test_low_wall_blocks_same_height_units() -> void:
	assert_false(_los(_pair(["S.w.T"], Vector2i(0, 0), Vector2i(4, 0)).build()))


func test_high_wall_blocks() -> void:
	assert_false(_los(_pair(["S.W.T"], Vector2i(0, 0), Vector2i(4, 0)).build()))


func test_friendly_unit_in_between_blocks() -> void:
	var state := _pair(["S.U.T"], Vector2i(0, 0), Vector2i(4, 0)).unit(1, Vector2i(2, 0)).build()
	assert_false(_los(state))


func test_hostile_unit_in_between_blocks() -> void:
	var state := _pair(["S.U.T"], Vector2i(0, 0), Vector2i(4, 0)).unit(2, Vector2i(2, 0)).build()
	assert_false(_los(state))


func test_flying_unit_in_between_blocks() -> void:
	var state := _pair(["S.U.T"], Vector2i(0, 0), Vector2i(4, 0)).flyer(3, Vector2i(2, 0)).build()
	assert_false(_los(state))


func test_wall_in_another_row_does_not_block() -> void:
	assert_true(_los(_pair([".w...", "S...T"], Vector2i(0, 1), Vector2i(4, 1)).build()))


# --- The §3.1 height table ---

func test_2x2_shooter_fires_over_a_low_wall() -> void:
	assert_true(_los(_pair(["...w...", "...w..."], Vector2i(0, 0), Vector2i(6, 0), 2).build()))


func test_2x2_shooter_is_blocked_by_a_high_wall() -> void:
	assert_false(_los(_pair(["...W...", "...W..."], Vector2i(0, 0), Vector2i(6, 0), 2).build()))


func test_2x2_shooter_fires_over_1x1_units() -> void:
	var state := _pair([".......", "......."], Vector2i(0, 0), Vector2i(6, 0), 2) \
		.unit(1, Vector2i(3, 0)).unit(1, Vector2i(3, 1)).build()
	assert_true(_los(state))


func test_2x2_shooter_is_blocked_by_a_2x2_unit() -> void:
	var state := _pair(["........", "........"], Vector2i(0, 0), Vector2i(7, 0), 2) \
		.unit(1, Vector2i(3, 0), 2).build()
	assert_false(_los(state))


func test_titan_fires_over_a_high_wall() -> void:
	var rows := ["....W....", "....W....", "....W...."]
	assert_true(_los(_pair(rows, Vector2i(0, 0), Vector2i(8, 1), 3).build()))


func test_titan_is_blocked_by_a_3x3_unit() -> void:
	var rows := [".........", ".........", "........."]
	var state := _pair(rows, Vector2i(0, 0), Vector2i(8, 1), 3).unit(1, Vector2i(4, 0), 3).build()
	assert_false(_los(state))


func test_tall_target_is_seen_over_a_low_wall() -> void:
	# A 2x2 target (height 2) is visible to a 1x1 shooter over a low wall.
	assert_true(_los(_pair(["..w...", "..w..."], Vector2i(0, 0), Vector2i(4, 0), 1, 2).build()))


# --- Tracing details ---

func test_corner_with_one_blocked_side_is_clear() -> void:
	assert_true(_los(_pair(["Sw.", "...", "..T"], Vector2i(0, 0), Vector2i(2, 2)).build()))


func test_corner_with_both_sides_blocked_is_blocked() -> void:
	assert_false(_los(_pair(["Sw.", "w..", "..T"], Vector2i(0, 0), Vector2i(2, 2)).build()))


func test_multi_tile_target_is_visible_if_any_cell_is() -> void:
	# The high wall hides the target's lower-left cell (4,1) but not (4,0).
	var rows := ["......", "...W.."]
	assert_true(_los(_pair(rows, Vector2i(0, 1), Vector2i(4, 0), 1, 2).build()))
	assert_false(_los(_pair(rows, Vector2i(0, 1), Vector2i(4, 1)).build()), "contrast: the 1x1 target behind the wall")


func test_hypothetical_anchor_ignores_the_shooters_real_cells() -> void:
	var state := _pair(["S.....T"], Vector2i(2, 0), Vector2i(6, 0)).build()
	assert_true(LineOfSight.has_line(state, state.unit(1), Vector2i(0, 0), state.unit(2)))


func test_height_zero_cells_never_block() -> void:
	# Shooter, target and the unit in between all have height 0: the threshold is 0, but nothing blocks.
	var b := BattleBuilder.new().map(["S.U.T"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.HEIGHT: 0}) \
		.unit(2, Vector2i(4, 0)).with_stats({StatIds.HEIGHT: 0}) \
		.unit(1, Vector2i(2, 0)).with_stats({StatIds.HEIGHT: 0})
	assert_true(_los(b.build()))
