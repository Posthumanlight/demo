extends GutTest
## Line of sight (docs/design/attacks-and-damage.md §3). Unit 1 is always the viewer (side 1), unit 2 the target
## (side 2). Map legend: . open, w low wall (see-through), W high wall (blocks), ^ forest (conceals); letters are
## just open ground.

const GROUND := UnitDef.MODE_GROUND


func _sees(state: BattleState, anchor := Vector2i(-1, -1)) -> bool:
	var viewer := state.unit(1)
	return LineOfSight.can_see(state, viewer, viewer.anchor if anchor == Vector2i(-1, -1) else anchor, state.unit(2))


## Viewer (side 1) and target (side 2) on one row, with optional tags.
func _pair(rows: Array, viewer: Vector2i, target: Vector2i, viewer_tags: Array[StringName] = [],
		target_tags: Array[StringName] = [], target_size := 1) -> BattleBuilder:
	return BattleBuilder.new().map(rows).unit(1, viewer, 1, 5, GROUND, viewer_tags) \
		.unit(2, target, target_size, 5, GROUND, target_tags)


func _row(row: String, viewer_tags: Array[StringName] = [], target_tags: Array[StringName] = []) -> BattleBuilder:
	return _pair([row], Vector2i(0, 0), Vector2i(row.length() - 1, 0), viewer_tags, target_tags)


# --- Terrain ---

func test_open_ground_is_clear() -> void:
	assert_true(_sees(_row("S...T").build()))


func test_high_wall_blocks() -> void:
	assert_false(_sees(_row("S.W.T").build()))


func test_low_wall_is_see_through() -> void:
	assert_true(_sees(_row("S.w.T").build()))


func test_forest_between_does_not_block() -> void:
	assert_true(_sees(_row("S.^.T").build()))


# --- Units ---

func test_hostile_unit_in_between_blocks() -> void:
	assert_false(_sees(_row("S.U.T").unit(2, Vector2i(2, 0)).build()))


func test_friendly_unit_in_between_does_not_block() -> void:
	assert_true(_sees(_row("S.U.T").unit(1, Vector2i(2, 0)).build()))


func test_hostile_flyer_in_between_blocks() -> void:
	assert_false(_sees(_row("S.U.T").flyer(2, Vector2i(2, 0)).build()))


func test_unit_hostile_to_the_viewer_but_allied_to_the_target_blocks() -> void:
	assert_false(_sees(_row("S.U.T").unit(3, Vector2i(2, 0)).alliance([2, 3]).build()))


func test_viewers_ally_that_is_hostile_to_the_target_does_not_block() -> void:
	assert_true(_sees(_row("S.U.T").unit(3, Vector2i(2, 0)).alliance([1, 3]).build()))


func test_blocks_sight_friendly_unit_blocks() -> void:
	var state := _row("S.U.T").unit(1, Vector2i(2, 0), 1, 5, GROUND, [SightTags.BLOCKS_SIGHT]).build()
	assert_false(_sees(state))


func test_never_blocks_sight_hostile_unit_does_not_block() -> void:
	var state := _row("S.U.T").unit(2, Vector2i(2, 0), 1, 5, GROUND, [SightTags.NEVER_BLOCKS_SIGHT]).build()
	assert_true(_sees(state))


func test_blocks_sight_wins_over_never_blocks_sight() -> void:
	var tags: Array[StringName] = [SightTags.NEVER_BLOCKS_SIGHT, SightTags.BLOCKS_SIGHT]
	assert_false(_sees(_row("S.U.T").unit(1, Vector2i(2, 0), 1, 5, GROUND, tags).build()))


# --- Concealment ---

func test_target_fully_in_forest_is_hidden() -> void:
	assert_false(_sees(_row("S...^").build()))
	assert_false(_sees(_row("S^").build()), "even when adjacent")


func test_viewer_fully_in_forest_is_blind() -> void:
	assert_false(_sees(_row("^...T").build()))


func test_units_in_the_same_forest_do_not_see_each_other() -> void:
	assert_false(_sees(_row("^^").build()))


func test_2x2_target_partly_in_forest_is_visible() -> void:
	assert_true(_sees(_pair(["....^^", "....^."], Vector2i(0, 0), Vector2i(4, 0), [], [], 2).build()))


func test_2x2_target_fully_in_forest_is_hidden() -> void:
	assert_false(_sees(_pair(["....^^", "....^^"], Vector2i(0, 0), Vector2i(4, 0), [], [], 2).build()))


func test_concealment_is_judged_at_the_hypothetical_anchor() -> void:
	var state := _row("^...T").build()
	assert_true(_sees(state, Vector2i(1, 0)), "stepping out of the forest")
	var open := _row(".^..T").build()
	assert_false(_sees(open, Vector2i(1, 0)), "stepping into the forest")


# --- Exemptions ---

func test_towering_viewer_sees_through_a_wall_and_into_forest() -> void:
	assert_true(_sees(_row("S.W.T", [&"towering"]).build()))
	assert_true(_sees(_row("S...^", [&"towering"]).build()))


func test_towering_target_is_seen_through_a_wall_and_in_forest() -> void:
	assert_true(_sees(_row("S.W.T", [], [&"towering"]).build()))
	assert_true(_sees(_row("S...^", [], [&"towering"]).build()))


func test_towering_hostile_unit_still_blocks() -> void:
	assert_false(_sees(_row("S.U.T").unit(2, Vector2i(2, 0), 1, 5, GROUND, [&"towering"]).build()))


func test_artillery_viewer_sees_through_a_wall_and_into_forest() -> void:
	assert_true(_sees(_row("S.W.T", [&"artillery"]).build()))
	assert_true(_sees(_row("S...^", [&"artillery"]).build()))


func test_artillery_target_still_needs_a_line() -> void:
	assert_false(_sees(_row("S.W.T", [], [&"artillery"]).build()))


# --- Tracing details ---

func test_corner_with_one_blocked_side_is_clear() -> void:
	assert_true(_sees(_pair(["SW.", "...", "..T"], Vector2i(0, 0), Vector2i(2, 2)).build()))


func test_corner_with_both_sides_blocked_is_blocked() -> void:
	assert_false(_sees(_pair(["SW.", "W..", "..T"], Vector2i(0, 0), Vector2i(2, 2)).build()))


func test_multi_tile_target_is_visible_if_any_cell_is() -> void:
	# The high wall hides the target's lower-left cell (4,1) but not (4,0).
	var rows := ["......", "...W.."]
	assert_true(_sees(_pair(rows, Vector2i(0, 1), Vector2i(4, 0), [], [], 2).build()))
	assert_false(_sees(_pair(rows, Vector2i(0, 1), Vector2i(4, 1)).build()), "contrast: the 1x1 target behind the wall")


func test_hypothetical_anchor_ignores_the_viewers_real_cells() -> void:
	# The viewer blocks everyone's lines, but never its own, even where it really stands.
	var state := _pair(["S.....T"], Vector2i(2, 0), Vector2i(6, 0), [SightTags.BLOCKS_SIGHT]).build()
	assert_true(_sees(state, Vector2i(0, 0)))
