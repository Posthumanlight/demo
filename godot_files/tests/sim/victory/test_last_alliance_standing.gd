extends GutTest
## Last alliance standing (docs/design/objectives-and-victory.md §1).

var condition := LastAllianceStanding.new()


func _kill(state: BattleState, id: int) -> void:
	var unit := state.unit(id)
	unit.health.take_damage(1000000, unit.stats.value(StatIds.HP))
	state.kill_unit(unit)


func test_hostile_sides_with_units_are_undecided() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(2, 0)).build()
	assert_null(condition.evaluate(state))


func test_last_side_with_units_wins() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(2, 0)).build()
	_kill(state, 2)
	var outcome := condition.evaluate(state)
	assert_not_null(outcome)
	assert_eq(outcome.winner_sides, PackedInt32Array([1]))
	assert_eq(outcome.reason, BattleOutcome.REASON_LAST_ALLIANCE)
	assert_false(outcome.is_draw())


func test_allied_sides_left_win_together() -> void:
	var state := BattleBuilder.new().map(["......"]) \
		.unit(2, Vector2i(0, 0)).unit(1, Vector2i(2, 0)).unit(3, Vector2i(4, 0)).alliance([1, 2]).build()
	assert_null(condition.evaluate(state), "side 3 is still hostile")
	_kill(state, 3)
	assert_eq(condition.evaluate(state).winner_sides, PackedInt32Array([1, 2]))


func test_nobody_left_is_a_draw() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(2, 0)).build()
	_kill(state, 1)
	_kill(state, 2)
	var outcome := condition.evaluate(state)
	assert_not_null(outcome)
	assert_true(outcome.is_draw())


func test_victory_rules_return_the_first_decided_outcome() -> void:
	var rules := VictoryRules.new().register(condition)
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(2, 0)).build()
	assert_null(rules.evaluate(state))
	_kill(state, 1)
	assert_eq(rules.evaluate(state).winner_sides, PackedInt32Array([2]))
