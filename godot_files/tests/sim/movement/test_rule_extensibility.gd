extends GutTest
## Proves a movement rule using ends_movement (how the future ZoC rule will work)
## can be added by registration only, and that Pathfinder and the order handler
## both respect it — without changing any existing rule.


class StopAtRule extends MovementRule:
	var cell: Vector2i

	func _init(p_cell: Vector2i) -> void:
		cell = p_cell

	func ends_movement(_ctx: MoveContext, anchor: Vector2i) -> bool:
		return anchor == cell


var services: BattleServices


func before_each() -> void:
	services = BattleServices.create_default()
	services.rules_factory.register_rule(func(unit: BattleUnit) -> MovementRule:
		return null if unit.has_tag(&"ignores_zoc") else StopAtRule.new(Vector2i(2, 0)))


func _state(tags: Array[StringName] = []) -> BattleState:
	return BattleBuilder.new().map(["......"]).unit(1, Vector2i(0, 0), 1, 5, UnitDef.MODE_GROUND, tags).build()


func test_pathfinder_stops_expanding_at_the_cell() -> void:
	var state := _state()
	var reach := services.pathfinder.reachable(state, state.unit(1))
	assert_true(reach.can_stop_at(Vector2i(2, 0)))
	assert_false(reach.is_reachable(Vector2i(3, 0)))


func test_validator_rejects_continuing_past_the_cell() -> void:
	var path: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	var r := services.processor.process(_state(), MoveOrder.new(1, path))
	assert_eq(r.code, OrderResult.Code.MOVEMENT_ENDED)


func test_validator_accepts_ending_on_the_cell() -> void:
	var path: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0)]
	assert_true(services.processor.process(_state(), MoveOrder.new(1, path)).is_ok())


func test_tag_exempts_unit_from_the_rule() -> void:
	var tags: Array[StringName] = [&"ignores_zoc"]
	var state := _state(tags)
	assert_true(services.pathfinder.reachable(state, state.unit(1)).is_reachable(Vector2i(4, 0)))
