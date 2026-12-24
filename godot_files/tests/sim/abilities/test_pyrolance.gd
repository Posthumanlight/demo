extends GutTest
## Magi Synesis' Pyrolance (docs/design/abilities.md §3.2, §5.1): a piercing line 10 tiles long, measured like
## attack range, for 150 % of the basic attack; it ends the turn and is then unusable for her next 4 turns.
## Amounts are worked out from her stats file, so tuning her attack doesn't break these tests.

const Code = OrderResult.Code
const ID := &"pyrolance"
const COUNT := 10
const HP := 1000
const RANGE := 10

var services: BattleServices


func before_each() -> void:
	services = BattleServices.create_default()


static func _aim(cell: Vector2i) -> UseAbilityOrder:
	return UseAbilityOrder.new(1, ID, AbilityTarget.at_cell(cell))


## A battle on `rows` with ten Synesis (unit 1, side 1) at `at`; she is the fastest, so she acts first.
## `others`: [side, anchor] or [side, anchor, defence], units 2, 3...
func _battle(rows: Array, at: Vector2i, others: Array) -> BattleState:
	var builder := BattleBuilder.new().map(rows) \
		.typed_unit(TestContent.unit_def(&"magi_synesis"), 1, at).count(COUNT)
	for other: Array in others:
		builder.unit(other[0], other[1]).with_stats({StatIds.HP: HP, StatIds.DEFENCE: other[2] if other.size() > 2 else 0})
	var state := builder.build()
	services.engine.start_battle(state)
	assert_eq(state.turns.active_id(), 1, "Synesis acts first")
	return state


static func _open_rows(width: int, height: int) -> Array:
	var rows := []
	for y in height:
		rows.append(".".repeat(width))
	return rows


## The cells the shipped ability covers when unit 1 aims at `cell`.
func _covered(state: BattleState, cell: Vector2i) -> Array[Vector2i]:
	var user := state.unit(1)
	return services.abilities.find(user, ID).targeting.area_cells(state, user, AbilityTarget.at_cell(cell))


## [target id, amount] of every hit, in order.
static func _hits(events: Array[BattleEvent]) -> Array:
	var hits := []
	for event in events:
		var damage := event as DamageDealtEvent
		if damage != null:
			hits.append([damage.target_id, damage.amount])
	return hits


func test_synesis_has_it_and_the_noviate_does_not() -> void:
	var rules := RulesData.load_default()
	var ids_of := func(unit_id: StringName) -> Array:
		var type := rules.unit_types.get_type(TestContent.unit_def(unit_id))
		assert_true(type.is_ok(), str(type.errors))
		return (type.value as UnitType).abilities.map(func(a: AbilityDef) -> StringName: return a.id)
	assert_has(ids_of.call(&"magi_synesis"), ID)
	assert_does_not_have(ids_of.call(&"magi_noviate"), ID)


func test_it_reaches_10_tiles_straight_and_7_diagonally() -> void:
	var state := _battle(_open_rows(16, 16), Vector2i(0, 0), [[2, Vector2i(15, 0)]])
	var straight := _covered(state, Vector2i(3, 0))
	assert_eq(straight.size(), 10, "10 tiles however near the aimed tile is")
	assert_eq(straight.back(), Vector2i(10, 0))
	assert_eq(_covered(state, Vector2i(15, 0)), straight, "and however far")
	var diagonal := _covered(state, Vector2i(2, 2))
	assert_eq(diagonal.size(), 7, "a diagonal step counts 1.5 tiles")
	assert_eq(diagonal.back(), Vector2i(7, 7))


## In every direction the line covers exactly the cells on its path that an attack of range 10 would reach.
func test_every_direction_ends_where_a_range_of_10_ends() -> void:
	var at := Vector2i(12, 12)
	var state := _battle(_open_rows(25, 25), at, [[2, Vector2i(0, 0)]])
	for aim: Vector2i in [Vector2i(14, 13), Vector2i(13, 15), Vector2i(9, 11), Vector2i(7, 17), Vector2i(12, 3)]:
		var covered := _covered(state, aim)
		var path := GridLine.trace(at, at + (aim - at) * 12).cells
		assert_eq(covered, path.slice(1, covered.size() + 1), "no gaps toward %s" % aim)
		assert_lte(GridMath.distance(covered.back() - at), RANGE, "%s: the last cell is in range" % aim)
		assert_gt(GridMath.distance(path[covered.size() + 1] - at), RANGE, "%s: the next one is not" % aim)


## The range is measured from the footprint, like an attack's.
func test_a_measured_line_starts_at_the_footprint_of_a_bigger_user() -> void:
	var state := BattleBuilder.new().map(_open_rows(16, 4)).unit(1, Vector2i(0, 0), 2).unit(2, Vector2i(15, 3)).build()
	var shape := AbilityFixtures.line(RANGE)
	shape.measured_as_range = true
	var covered := shape.cells(state, state.unit(1), Vector2i(5, 0))
	assert_eq([covered.front(), covered.back()], [Vector2i(2, 0), Vector2i(11, 0)])


## Other lines (the gunship's Line Shot) still count cells.
func test_a_line_counts_cells_unless_told_otherwise() -> void:
	var state := BattleBuilder.new().map(_open_rows(12, 12)).unit(1, Vector2i(0, 0)).unit(2, Vector2i(11, 0)).build()
	assert_eq(AbilityFixtures.line(6).cells(state, state.unit(1), Vector2i(1, 1)).size(), 6)


func test_it_hits_every_enemy_on_the_line_for_150_percent_and_no_one_else() -> void:
	# Enemies 2 and 4 on the line (4 with defence 10), ally 3 between them, enemy 5 beside it, enemy 6 one too far.
	var state := _battle(_open_rows(13, 2), Vector2i(0, 0), [[2, Vector2i(2, 0)], [1, Vector2i(3, 0)],
		[2, Vector2i(10, 0), 10], [2, Vector2i(5, 1)], [2, Vector2i(11, 0)]])
	var full := state.unit(1).stats.value(StatIds.ATTACK) * COUNT * 150 / 100
	var order := _aim(Vector2i(1, 0))
	var preview := services.abilities.preview(state, order)
	var result := services.engine.submit(state, order)
	assert_true(result.is_ok(), result.message)
	assert_eq(_hits(result.events), [[2, full], [4, full * 100 / 110]], "nearest first, each against its own defence")
	for id: int in [3, 5, 6]:
		assert_eq(state.unit(id).health.top_hp, HP, "unit %d is untouched" % id)
	assert_eq(preview.affected_ids, [2, 4] as Array[int], "the preview names the same units")
	assert_eq((preview.damage[2] as DamagePreview).normal.amount, full, "and the same damage")


func test_walls_stop_it_but_low_walls_forest_and_units_do_not() -> void:
	var state := _battle(["..w^..W..."], Vector2i(0, 0), [[2, Vector2i(4, 0)], [2, Vector2i(5, 0)], [2, Vector2i(8, 0)]])
	assert_eq(_covered(state, Vector2i(9, 0)).back(), Vector2i(5, 0), "up to the wall")
	var result := services.engine.submit(state, _aim(Vector2i(9, 0)))
	assert_true(result.is_ok(), result.message)
	assert_eq(_hits(result.events).map(func(hit: Array) -> int: return hit[0]), [2, 3])


func test_she_may_move_first_and_her_turn_ends_with_it() -> void:
	var state := _battle(_open_rows(12, 2), Vector2i(0, 0), [[2, Vector2i(5, 1)]])
	var path: Array[Vector2i] = [Vector2i(0, 1)]
	assert_true(services.engine.submit(state, MoveOrder.new(1, path)).is_ok())
	var result := services.engine.submit(state, _aim(Vector2i(1, 1)))
	assert_true(result.is_ok(), result.message)
	assert_eq(_hits(result.events).size(), 1)
	assert_eq(state.turns.active_id(), 2, "her turn is over")


func test_it_is_unusable_on_her_next_4_turns() -> void:
	var state := _battle(_open_rows(12, 1), Vector2i(0, 0), [[2, Vector2i(5, 0)]])
	var order := _aim(Vector2i(1, 0))
	assert_true(services.engine.submit(state, order).is_ok())
	for turn in range(1, 5):
		assert_true(services.engine.submit(state, EndTurnOrder.new(2)).is_ok())
		assert_eq(services.engine.validate(state, order).code, Code.ON_COOLDOWN, "her turn %d after it" % turn)
		assert_true(services.engine.submit(state, EndTurnOrder.new(1)).is_ok())
	assert_true(services.engine.submit(state, EndTurnOrder.new(2)).is_ok())
	assert_true(services.engine.validate(state, order).is_ok(), "ready again on her 5th turn after it")
