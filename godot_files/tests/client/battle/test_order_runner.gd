extends GutTest
## OrderRunner: submits a batch of orders through the engine for the controllers (stop at the first rejection,
## report interruptions).

var services: BattleServices


func before_all() -> void:
	services = BattleServices.create_default()


func _duel() -> BattleState:
	var state := BattleBuilder.new().map(["......", "......"]) \
		.unit(1, Vector2i(0, 0), 1, 5).with_stats({StatIds.SPEED: 9, StatIds.ATTACK: 50}).count(10) \
		.unit(1, Vector2i(0, 1)).with_stats({StatIds.SPEED: 1}) \
		.unit(2, Vector2i(4, 0)).with_stats({StatIds.SPEED: 5, StatIds.HP: 1000, StatIds.ATTACK: 10}).build()
	services.engine.start_battle(state)
	return state


func test_runner_collects_events_of_accepted_orders() -> void:
	var state := _duel()
	var outcome := OrderRunner.submit_all(services.engine, state, [MoveOrder.new(1, [Vector2i(1, 0)])])
	assert_eq(outcome.rejection, "")
	assert_eq(outcome.events[0].event_type(), UnitMovedEvent.TYPE)


func test_runner_stops_at_first_rejection() -> void:
	var state := _duel()
	var outcome := OrderRunner.submit_all(services.engine, state,
		[EndTurnOrder.new(1), EndTurnOrder.new(1), EndTurnOrder.new(3)])
	assert_string_contains(outcome.rejection, "not the active actor")
	assert_eq(state.turns.active_id(), 3, "the third order never ran")
	assert_false(outcome.events.is_empty(), "the first order's events are kept")


func test_runner_reports_interruption() -> void:
	var state := _duel()
	TriggerFixtures.install(services, state,
		TriggerListener.new(&"trap", UnitMovedEvent.TYPE, _Kill.new(), 3, _HostileToOwner.new()))
	var outcome := OrderRunner.submit_all(services.engine, state,
		[AttackOrder.new(1, 3, [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)])])
	assert_string_starts_with(outcome.rejection, "Attack interrupted: ")


## Kills the event's unit.
class _Kill:
	extends TriggerAction

	func run(state: BattleState, context: ConditionContext, services: TriggerServices) -> Array[BattleEvent]:
		var request := DamageRequest.new(context.self_holder, context.source)
		request.percent = 1_000_000
		request.ignores_defence = true
		return services.damage.deal(state, request)


## The event's unit is alive and hostile to the rule's owner.
class _HostileToOwner:
	extends Condition

	func is_met(context: ConditionContext) -> bool:
		var owner: BattleUnit = context.self_holder
		var unit: BattleUnit = context.source
		var battle := context.state as BattleState
		return owner != null and unit != null and battle.unit(unit.id) != null \
			and battle.relations.is_hostile(owner.side, unit.side)
