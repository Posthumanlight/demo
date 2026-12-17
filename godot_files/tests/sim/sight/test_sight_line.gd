extends GutTest
## SightLine: the one trace + corner rule (docs/design/attacks-and-damage.md §3.4), over terrain-only blockers.
## Map legend: . open, w low wall (see-through), W high wall (blocks), ^ forest (conceals, never blocks a line).


func _blockers(rows: Array) -> TerrainSightBlockers:
	var normalized := PackedStringArray()
	for row: String in rows:
		normalized.append(row.replace("S", ".").replace("T", "."))
	var map: BattleMapDef = AsciiMapParser.parse(normalized, BattleBuilder.new().legend()).value
	return TerrainSightBlockers.create(BattleGrid.new(map))


func _clear(rows: Array, from: Vector2i, to: Vector2i) -> bool:
	return SightLine.is_clear(from, to, _blockers(rows))


func test_open_row_is_clear() -> void:
	assert_true(_clear(["S...T"], Vector2i(0, 0), Vector2i(4, 0)))


func test_high_wall_blocks() -> void:
	assert_false(_clear(["S.W.T"], Vector2i(0, 0), Vector2i(4, 0)))


func test_low_wall_does_not_block() -> void:
	assert_true(_clear(["S.w.T"], Vector2i(0, 0), Vector2i(4, 0)))


func test_forest_does_not_block_a_passing_line() -> void:
	assert_true(_clear(["S.^.T"], Vector2i(0, 0), Vector2i(4, 0)))


func test_end_cells_never_block() -> void:
	assert_true(_clear(["W...W"], Vector2i(0, 0), Vector2i(4, 0)))


func test_corner_with_one_blocked_side_is_clear() -> void:
	assert_true(_clear(["SW.", "...", "..T"], Vector2i(0, 0), Vector2i(2, 2)))


func test_corner_with_both_sides_blocked_is_blocked() -> void:
	assert_false(_clear(["SW.", "W..", "..T"], Vector2i(0, 0), Vector2i(2, 2)))


func test_step_blocked_uses_the_same_corner_rule() -> void:
	var one_side := _blockers(["SW", ".."])
	var both_sides := _blockers(["SW", "W."])
	assert_false(SightLine.step_blocked(Vector2i(0, 0), Vector2i(1, 1), one_side))
	assert_true(SightLine.step_blocked(Vector2i(0, 0), Vector2i(1, 1), both_sides))
	assert_eq(SightLine.step_blocked(Vector2i(0, 0), Vector2i(1, 1), both_sides),
		not SightLine.is_clear(Vector2i(0, 0), Vector2i(1, 1), both_sides), "agrees with is_clear")


func test_step_into_a_blocking_cell_is_blocked() -> void:
	var b := _blockers(["SW."])
	assert_true(SightLine.step_blocked(Vector2i(0, 0), Vector2i(1, 0), b))
	assert_false(SightLine.step_blocked(Vector2i(1, 0), Vector2i(2, 0), b), "leaving a wall is free")


func test_off_board_cells_never_block() -> void:
	assert_false(_blockers(["."]).blocks(Vector2i(-1, 0)))
