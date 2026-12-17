extends GutTest
## Ability targeting (docs/design/abilities.md §5): legality checks, affected units and their order,
## and the AbilityTarget value.

const Code = OrderResult.Code
const Rel = TargetFilter.Relation


func _ids(units: Array) -> Array[int]:
	var out: Array[int] = []
	for u: BattleUnit in units:
		out.append(u.id)
	return out


func _json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


# --- AbilityTarget ---------------------------------------------------------------------------------------

func test_unit_target_dict() -> void:
	var t := AbilityTarget.unit(7)
	assert_true(t.is_unit())
	assert_eq(t.unit_id, 7)
	assert_eq(t.to_dict(), {"unit": 7})


func test_cell_target_dict() -> void:
	var t := AbilityTarget.at_cell(Vector2i(3, 1))
	assert_false(t.is_unit())
	assert_eq(t.cell, Vector2i(3, 1))
	assert_eq(t.to_dict(), {"cell": [3, 1]})


func test_targets_survive_a_json_round_trip() -> void:
	var u := AbilityTarget.from_dict(_json(AbilityTarget.unit(12).to_dict()))
	assert_true(u.is_unit())
	assert_eq(u.unit_id, 12)
	assert_typeof(u.unit_id, TYPE_INT)
	var c := AbilityTarget.from_dict(_json(AbilityTarget.at_cell(Vector2i(4, 9)).to_dict()))
	assert_false(c.is_unit())
	assert_eq(c.cell, Vector2i(4, 9))


func test_malformed_target_dict_decodes_to_null() -> void:
	assert_null(AbilityTarget.from_dict({}))
	assert_null(AbilityTarget.from_dict({"cell": [1]}))


# --- TargetFilter ----------------------------------------------------------------------------------------

func test_filter_relations() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(1, Vector2i(1, 0)) \
		.unit(2, Vector2i(2, 0)).unit(3, Vector2i(3, 0)).alliance([1, 2]).build()
	var user := state.unit(1)
	var own := state.unit(2)
	var ally := state.unit(3)
	var enemy := state.unit(4)
	var hostile := AbilityFixtures.filter(Rel.HOSTILE)
	var friendly := AbilityFixtures.filter(Rel.FRIENDLY)
	var own_side := AbilityFixtures.filter(Rel.OWN_SIDE)
	var any := AbilityFixtures.filter(Rel.ANY)
	assert_eq([hostile.accepts(state, user, own), hostile.accepts(state, user, ally), hostile.accepts(state, user, enemy)],
		[false, false, true])
	assert_eq([friendly.accepts(state, user, own), friendly.accepts(state, user, ally), friendly.accepts(state, user, enemy)],
		[true, true, false])
	assert_eq([own_side.accepts(state, user, own), own_side.accepts(state, user, ally), own_side.accepts(state, user, enemy)],
		[true, false, false])
	assert_eq([any.accepts(state, user, own), any.accepts(state, user, ally), any.accepts(state, user, enemy)],
		[true, true, true])


func test_filter_tag_query() -> void:
	var state := BattleBuilder.new().map(["..."]).unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(1, 0), 1, 5, UnitDef.MODE_GROUND, [&"infantry"]).unit(2, Vector2i(2, 0)).build()
	var f := AbilityFixtures.filter(Rel.HOSTILE, TagQuery.create([&"infantry"]))
	assert_true(f.accepts(state, state.unit(1), state.unit(2)))
	assert_false(f.accepts(state, state.unit(1), state.unit(3)))


# --- Unit targeting --------------------------------------------------------------------------------------

func test_strike_on_a_hostile_is_legal() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 0)).commander(1).build()
	var strike := AbilityFixtures.strike()
	assert_true(strike.targeting.check(state, state.commander_of(1), AbilityTarget.unit(2)).is_ok())


func test_strike_on_a_friendly_is_an_invalid_target() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 0)).commander(1).build()
	var strike := AbilityFixtures.strike()
	assert_eq(strike.targeting.check(state, state.commander_of(1), AbilityTarget.unit(1)).code, Code.INVALID_TARGET)


func test_unit_targeting_unknown_unit() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 0)).commander(1).build()
	var targeting := AbilityFixtures.strike().targeting
	assert_eq(targeting.check(state, state.commander_of(1), AbilityTarget.unit(99)).code, Code.UNKNOWN_TARGET)
	# A commander is not a unit target.
	var commander_id := state.commander_of(1).id
	assert_eq(targeting.check(state, state.commander_of(1), AbilityTarget.unit(commander_id)).code, Code.UNKNOWN_TARGET)


func test_unit_targeting_rejects_a_cell() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 0)).commander(1).build()
	var targeting := AbilityFixtures.strike().targeting
	assert_eq(targeting.check(state, state.commander_of(1), AbilityTarget.at_cell(Vector2i(3, 0))).code,
		Code.INVALID_TARGET)


func test_dead_unit_is_an_unknown_target() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 0)).commander(1).build()
	var target := state.unit(2)
	target.health.take_damage(10000, 1)
	state.kill_unit(target)
	var targeting := AbilityFixtures.strike().targeting
	assert_eq(targeting.check(state, state.commander_of(1), AbilityTarget.unit(2)).code, Code.UNKNOWN_TARGET)


func test_commander_user_ignores_range_and_line_of_sight() -> void:
	var state := BattleBuilder.new().map(["..W.......", "..W.......", "..W......."]) \
		.unit(1, Vector2i(0, 1)).unit(2, Vector2i(9, 1)).commander(1).build()
	var targeting := AbilityFixtures.unit_targeting(Rel.HOSTILE, 1, true)
	assert_true(targeting.check(state, state.commander_of(1), AbilityTarget.unit(2)).is_ok())
	var cell := AbilityFixtures.cell_targeting(AbilityFixtures.square(2), Rel.HOSTILE, 1)
	assert_true(cell.check(state, state.commander_of(1), AbilityTarget.at_cell(Vector2i(8, 1))).is_ok())


func test_unit_user_range() -> void:
	var state := BattleBuilder.new().map(["........"]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 0)) \
		.unit(2, Vector2i(5, 0)).build()
	var targeting := AbilityFixtures.unit_targeting(Rel.HOSTILE, 3)
	assert_true(targeting.check(state, state.unit(1), AbilityTarget.unit(2)).is_ok())
	assert_eq(targeting.check(state, state.unit(1), AbilityTarget.unit(3)).code, Code.OUT_OF_RANGE)


func test_unit_user_range_counts_from_the_footprint() -> void:
	# The 2x2 user covers x 0..1: the target is 4 tiles from its footprint, 5 from its anchor.
	var state := BattleBuilder.new().map(["........", "........"]).unit(1, Vector2i(0, 0), 2) \
		.unit(2, Vector2i(5, 0)).build()
	assert_true(AbilityFixtures.unit_targeting(Rel.HOSTILE, 4).check(state, state.unit(1), AbilityTarget.unit(2)).is_ok())
	assert_eq(AbilityFixtures.unit_targeting(Rel.HOSTILE, 3).check(state, state.unit(1), AbilityTarget.unit(2)).code,
		Code.OUT_OF_RANGE)


func test_unit_user_unlimited_range() -> void:
	var state := BattleBuilder.new().map(["............"]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(11, 0)).build()
	var targeting := AbilityFixtures.unit_targeting(Rel.HOSTILE)
	assert_true(targeting.check(state, state.unit(1), AbilityTarget.unit(2)).is_ok())


func test_unit_user_line_of_sight() -> void:
	var state := BattleBuilder.new().map(["..W.."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(4, 0)).build()
	var with_los := AbilityFixtures.unit_targeting(Rel.HOSTILE, -1, true)
	assert_eq(with_los.check(state, state.unit(1), AbilityTarget.unit(2)).code, Code.NO_LINE_OF_SIGHT)
	var without_los := AbilityFixtures.unit_targeting(Rel.HOSTILE, -1, false)
	assert_true(without_los.check(state, state.unit(1), AbilityTarget.unit(2)).is_ok())


func test_corpse_in_forest_is_not_visible() -> void:
	# Concealment is judged on the corpse's last cells, like range.
	var state := BattleBuilder.new().map(["......^", "......."]).unit(1, Vector2i(0, 0)).unit(1, Vector2i(6, 0)) \
		.unit(2, Vector2i(0, 1)).build()
	var corpse := state.unit(2)
	corpse.health.take_damage(10000, 1)
	state.kill_unit(corpse)
	var with_los := AbilityFixtures.unit_targeting(Rel.FRIENDLY, -1, true, true)
	assert_eq(with_los.check(state, state.unit(1), AbilityTarget.unit(2)).code, Code.NO_LINE_OF_SIGHT)
	var without_los := AbilityFixtures.unit_targeting(Rel.FRIENDLY, -1, false, true)
	assert_true(without_los.check(state, state.unit(1), AbilityTarget.unit(2)).is_ok())


func test_unit_targeting_affects_just_the_target() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(2, 0)) \
		.unit(2, Vector2i(3, 0)).commander(1).build()
	var targeting := AbilityFixtures.strike().targeting
	assert_eq(_ids(targeting.affected(state, state.commander_of(1), AbilityTarget.unit(3))), [3] as Array[int])
	assert_eq(targeting.area_cells(state, state.commander_of(1), AbilityTarget.unit(3)), [Vector2i(3, 0)] as Array[Vector2i])


# --- Cell targeting --------------------------------------------------------------------------------------

func _bombard_state() -> BattleState:
	# 1: friendly in the square; 2: hostile 2x2 overlapping the square by one cell (4, 2); 3: hostile in the
	# square's corner; 4: hostile outside.
	return BattleBuilder.new().map(["......", "......", "......", "......", "......"]) \
		.unit(1, Vector2i(4, 1)).unit(2, Vector2i(4, 2), 2).unit(2, Vector2i(3, 1)).unit(2, Vector2i(0, 0)) \
		.commander(1).build()


func test_bombard_hits_only_hostiles_in_the_square_by_distance_then_id() -> void:
	var state := _bombard_state()
	var targeting := AbilityFixtures.bombard().targeting
	var target := AbilityTarget.at_cell(Vector2i(3, 1))
	var user := state.commander_of(1)
	assert_true(targeting.check(state, user, target).is_ok())
	assert_eq(_ids(targeting.affected(state, user, target)), [3, 2] as Array[int])
	var expected: Array[Vector2i] = [Vector2i(3, 1), Vector2i(4, 1), Vector2i(3, 2), Vector2i(4, 2)]
	assert_eq(targeting.area_cells(state, user, target), expected)


func test_affected_ties_on_distance_break_by_id() -> void:
	var state := BattleBuilder.new().map(["....", "....", "...."]) \
		.unit(2, Vector2i(2, 1)).unit(2, Vector2i(1, 2)).unit(2, Vector2i(2, 2)).unit(1, Vector2i(0, 0)) \
		.commander(1).build()
	var targeting := AbilityFixtures.cell_targeting(AbilityFixtures.square(2))
	var affected := targeting.affected(state, state.commander_of(1), AbilityTarget.at_cell(Vector2i(1, 1)))
	assert_eq(_ids(affected), [1, 2, 3] as Array[int])


func test_cell_targeting_rejects_a_unit_target_and_off_map_cells() -> void:
	var state := _bombard_state()
	var targeting := AbilityFixtures.bombard().targeting
	var user := state.commander_of(1)
	assert_eq(targeting.check(state, user, AbilityTarget.unit(2)).code, Code.INVALID_TARGET)
	assert_eq(targeting.check(state, user, AbilityTarget.at_cell(Vector2i(6, 0))).code, Code.INVALID_TARGET)
	assert_eq(targeting.check(state, user, AbilityTarget.at_cell(Vector2i(-1, 0))).code, Code.INVALID_TARGET)


func test_cell_targeting_unit_user_range() -> void:
	var state := BattleBuilder.new().map(["........"]).unit(1, Vector2i(0, 0)).build()
	var targeting := AbilityFixtures.cell_targeting(SingleShape.new(), Rel.HOSTILE, 3)
	assert_true(targeting.check(state, state.unit(1), AbilityTarget.at_cell(Vector2i(3, 0))).is_ok())
	assert_eq(targeting.check(state, state.unit(1), AbilityTarget.at_cell(Vector2i(4, 0))).code, Code.OUT_OF_RANGE)


func _line_state() -> BattleState:
	# 1: 2x2 user at (0, 0); 2: hostile on the diagonal; 3: friendly on the diagonal; 4: hostile 2x2 further
	# along; 5: hostile beside the line.
	var rows: Array[String] = []
	for y in 9:
		rows.append(".........")
	return BattleBuilder.new().map(rows).unit(1, Vector2i(0, 0), 2).unit(2, Vector2i(3, 3)) \
		.unit(1, Vector2i(4, 4)).unit(2, Vector2i(6, 6), 2).unit(2, Vector2i(4, 3)).build()


func test_line_shot_from_a_2x2_user_pierces_hostiles_only() -> void:
	var state := _line_state()
	var targeting := AbilityFixtures.cell_targeting(AbilityFixtures.line(6))
	var target := AbilityTarget.at_cell(Vector2i(5, 5))
	assert_true(targeting.check(state, state.unit(1), target).is_ok())
	assert_eq(_ids(targeting.affected(state, state.unit(1), target)), [2, 4] as Array[int])
	assert_eq(targeting.area_cells(state, state.unit(1), target)[0], Vector2i(2, 2))


func test_line_aimed_inside_the_users_footprint_is_invalid() -> void:
	var state := _line_state()
	var targeting := AbilityFixtures.cell_targeting(AbilityFixtures.line(6))
	assert_eq(targeting.check(state, state.unit(1), AbilityTarget.at_cell(Vector2i(1, 0))).code, Code.INVALID_TARGET)


func test_line_stopped_by_a_high_wall_spares_units_behind_it() -> void:
	var state := BattleBuilder.new().map(["........", "........", "...W....", "........"]) \
		.unit(1, Vector2i(0, 2)).unit(2, Vector2i(1, 2)).unit(2, Vector2i(5, 2)).build()
	var targeting := AbilityFixtures.cell_targeting(AbilityFixtures.line(6))
	var target := AbilityTarget.at_cell(Vector2i(2, 2))
	assert_eq(_ids(targeting.affected(state, state.unit(1), target)), [2] as Array[int])


func test_line_with_a_commander_user_is_invalid() -> void:
	var targeting := AbilityFixtures.cell_targeting(AbilityFixtures.line(6))
	var state := BattleBuilder.new().map(["....", "...."]).unit(1, Vector2i(0, 0)).commander(1).build()
	assert_eq(targeting.check(state, state.commander_of(1), AbilityTarget.at_cell(Vector2i(2, 0))).code,
		Code.INVALID_TARGET)
	assert_eq(targeting.affected(state, state.commander_of(1), AbilityTarget.at_cell(Vector2i(2, 0))).size(), 0)


func test_targeting_checks_change_nothing() -> void:
	var state := _bombard_state()
	var before := state.random.to_dict()
	var targeting := AbilityFixtures.bombard().targeting
	targeting.check(state, state.commander_of(1), AbilityTarget.at_cell(Vector2i(3, 1)))
	targeting.affected(state, state.commander_of(1), AbilityTarget.at_cell(Vector2i(3, 1)))
	assert_eq(state.random.to_dict(), before)
	assert_eq(state.sorted_unit_ids(), [1, 2, 3, 4] as Array[int])
