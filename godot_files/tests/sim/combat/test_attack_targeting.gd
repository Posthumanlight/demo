extends GutTest
## Who can attack whom (docs/design/attacks-and-damage.md §1–§3). Unit 1 is the attacker.

const Code = OrderResult.Code


func _check(state: BattleState, target_id: int, from_anchor := Reachability.NO_ANCHOR) -> OrderResult.Code:
	var attacker := state.unit(1)
	return AttackTargeting.check(state, attacker, state.unit(target_id), BasicAttack.profile_for(attacker), from_anchor).code


func _ranged(reach: int) -> Dictionary:
	return {StatIds.ATTACK_RANGE: reach}


func test_basic_attack_profile_melee() -> void:
	var state := BattleBuilder.new().map([".."]).unit(1, Vector2i(0, 0)).build()
	var p := BasicAttack.profile_for(state.unit(1))
	assert_eq(p.reach, 1)
	assert_true(p.is_melee)
	assert_false(p.requires_line_of_sight)
	assert_eq(p.tags, [CombatTags.ATTACK, CombatTags.MELEE])
	assert_eq(p.damage_stat, StatIds.ATTACK)


func test_basic_attack_profile_ranged() -> void:
	var state := BattleBuilder.new().map([".."]).unit(1, Vector2i(0, 0)).with_stats(_ranged(4)).build()
	var p := BasicAttack.profile_for(state.unit(1))
	assert_eq(p.reach, 4)
	assert_false(p.is_melee)
	assert_true(p.requires_line_of_sight)
	assert_eq(p.tags, [CombatTags.ATTACK, CombatTags.RANGED])


func test_cannot_attack_itself() -> void:
	var state := BattleBuilder.new().map([".."]).unit(1, Vector2i(0, 0)).build()
	assert_eq(_check(state, 1), Code.INVALID_TARGET)


func test_cannot_attack_an_ally() -> void:
	var state := BattleBuilder.new().map([".."]).unit(1, Vector2i(0, 0)).unit(1, Vector2i(1, 0)).build()
	assert_eq(_check(state, 2), Code.NOT_HOSTILE)


func test_cannot_attack_an_allied_side() -> void:
	var state := BattleBuilder.new().map([".."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(1, 0)) \
		.alliance([1, 2]).build()
	assert_eq(_check(state, 2), Code.NOT_HOSTILE)


func test_missing_target() -> void:
	var state := BattleBuilder.new().map([".."]).unit(1, Vector2i(0, 0)).build()
	assert_eq(_check(state, 99), Code.UNKNOWN_TARGET)


func test_dead_target_cannot_be_attacked() -> void:
	var state := BattleBuilder.new().map([".."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(1, 0)).build()
	var target := state.unit(2)
	target.health.take_damage(1000, 1)
	state.kill_unit(target)
	var attacker := state.unit(1)
	assert_eq(AttackTargeting.check(state, attacker, target, BasicAttack.profile_for(attacker)).code, Code.UNKNOWN_TARGET)


func test_melee_reaches_orthogonal_and_diagonal_neighbours() -> void:
	var state := BattleBuilder.new().map(["...", "..."]).unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(1, 0)).unit(2, Vector2i(1, 1)).unit(2, Vector2i(2, 0)).build()
	assert_eq(_check(state, 2), Code.OK)
	assert_eq(_check(state, 3), Code.OK)
	assert_eq(_check(state, 4), Code.OUT_OF_RANGE)


func test_2x2_melee_reaches_a_diagonal_neighbour() -> void:
	var state := BattleBuilder.new().map(["...", "...", "..."]).unit(1, Vector2i(0, 0), 2) \
		.unit(2, Vector2i(2, 2)).build()
	assert_eq(_check(state, 2), Code.OK)


func test_ranged_can_hit_adjacent_targets() -> void:
	var state := BattleBuilder.new().map([".."]).unit(1, Vector2i(0, 0)).with_stats(_ranged(4)) \
		.unit(2, Vector2i(1, 0)).build()
	assert_eq(_check(state, 2), Code.OK)


func test_range_is_a_hard_limit() -> void:
	var state := BattleBuilder.new().map(["......"]).unit(1, Vector2i(0, 0)).with_stats(_ranged(4)) \
		.unit(2, Vector2i(4, 0)).unit(2, Vector2i(5, 0)).build()
	assert_eq(_check(state, 2), Code.OK, "distance 4")
	assert_eq(_check(state, 3), Code.OUT_OF_RANGE, "distance 5")


func test_ranged_needs_line_of_sight() -> void:
	var state := BattleBuilder.new().map(["....."]).unit(1, Vector2i(0, 0)).with_stats(_ranged(4)) \
		.unit(2, Vector2i(4, 0)).unit(2, Vector2i(2, 0)).build()
	assert_eq(_check(state, 2), Code.NO_LINE_OF_SIGHT)


func test_friendly_unit_does_not_block_a_shot() -> void:
	var state := BattleBuilder.new().map(["....."]).unit(1, Vector2i(0, 0)).with_stats(_ranged(4)) \
		.unit(2, Vector2i(4, 0)).unit(1, Vector2i(2, 0)).build()
	assert_eq(_check(state, 2), Code.OK)


func test_ranged_cannot_shoot_from_a_planned_anchor_in_forest() -> void:
	var state := BattleBuilder.new().map([".^..."]).unit(1, Vector2i(0, 0)).with_stats(_ranged(4)) \
		.unit(2, Vector2i(4, 0)).build()
	var profile := BasicAttack.profile_for(state.unit(1))
	assert_eq(AttackTargeting.check(state, state.unit(1), state.unit(2), profile, Vector2i(1, 0)).code,
		Code.NO_LINE_OF_SIGHT)
	assert_eq(_check(state, 2), Code.OK, "from where it stands")


func test_melee_ignores_line_of_sight() -> void:
	# Diagonal neighbours with walls on both corners: no line of sight, but melee still reaches.
	var rows := [".W", "W."]
	var melee := BattleBuilder.new().map(rows).unit(1, Vector2i(0, 0)).unit(2, Vector2i(1, 1)).build()
	assert_eq(_check(melee, 2), Code.OK)
	var ranged := BattleBuilder.new().map(rows).unit(1, Vector2i(0, 0)).with_stats(_ranged(2)) \
		.unit(2, Vector2i(1, 1)).build()
	assert_eq(_check(ranged, 2), Code.NO_LINE_OF_SIGHT)


func test_check_from_a_hypothetical_anchor() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 0)).build()
	assert_eq(_check(state, 2), Code.OUT_OF_RANGE)
	assert_eq(_check(state, 2, Vector2i(2, 0)), Code.OK)


func test_targets_for_lists_attackable_units_in_id_order() -> void:
	var state := BattleBuilder.new().map(["......"]).unit(1, Vector2i(2, 0)).with_stats(_ranged(2)) \
		.unit(2, Vector2i(4, 0)).unit(2, Vector2i(3, 0)).unit(2, Vector2i(0, 0)).unit(2, Vector2i(5, 0)).build()
	# Unit 2 (x=4) is screened by the enemy at x=3 (unit 3, adjacent and attackable); unit 4 (x=0) is in range and
	# clear; unit 5 (x=5) is out of range.
	assert_eq(AttackTargeting.targets_for(state, state.unit(1)), [3, 4])
