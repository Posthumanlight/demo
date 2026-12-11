extends GutTest
## Rounds, turns, start-of-turn processing and battle end (turn-order-and-actions.md §1–§5).
## Units: 1 (side 1, speed 5), 2 (side 2, speed 5), 3 (side 1, speed 8). Round 1 order: 3, 1, 2.

var services: BattleServices
var state: BattleState


func before_each() -> void:
	services = BattleServices.create_default()
	state = BattleBuilder.new().map(["........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 5}) \
		.unit(2, Vector2i(6, 0)).with_stats({StatIds.SPEED: 5}) \
		.unit(1, Vector2i(1, 0)).with_stats({StatIds.SPEED: 8}).build()


func _types(events: Array[BattleEvent]) -> Array[StringName]:
	var out: Array[StringName] = []
	for e in events:
		out.append(e.event_type())
	return out


func _end_turn() -> Array[BattleEvent]:
	var r := services.engine.submit(state, EndTurnOrder.new(state.turns.active_id()))
	assert_true(r.is_ok(), r.message)
	return r.events


func _kill(id: int) -> void:
	var unit := state.unit(id)
	unit.health.take_damage(1000000, unit.stats.value(StatIds.HP))
	state.kill_unit(unit)


func test_start_battle_opens_round_one_with_the_fastest_unit() -> void:
	var events := services.turns.start_battle(state)
	assert_eq(_types(events), [BattleStartedEvent.TYPE, RoundStartedEvent.TYPE, TurnStartedEvent.TYPE])
	var round_started := events[1] as RoundStartedEvent
	assert_eq(round_started.round_number, 1)
	assert_eq(round_started.order, [3, 1, 2])
	assert_eq((events[2] as TurnStartedEvent).actor_id, 3)
	assert_eq(state.turns.round_number, 1)
	assert_eq(state.turns.active_id(), 3)


func test_ending_turns_walks_the_order() -> void:
	services.turns.start_battle(state)
	var events := _end_turn()
	assert_eq(_types(events), [TurnEndedEvent.TYPE, TurnStartedEvent.TYPE])
	assert_eq((events[0] as TurnEndedEvent).actor_id, 3)
	assert_eq(state.turns.active_id(), 1)
	_end_turn()
	assert_eq(state.turns.active_id(), 2)


func test_new_round_rotates_the_speed_ties() -> void:
	services.turns.start_battle(state)
	_end_turn()
	_end_turn()
	var events := _end_turn()
	assert_eq(_types(events), [TurnEndedEvent.TYPE, RoundEndedEvent.TYPE, RoundStartedEvent.TYPE, TurnStartedEvent.TYPE])
	assert_eq((events[1] as RoundEndedEvent).round_number, 1)
	var round_two := events[2] as RoundStartedEvent
	assert_eq(round_two.round_number, 2)
	assert_eq(round_two.order, [3, 2, 1], "side 2 now wins the speed-5 tie")


func test_dead_actors_are_skipped() -> void:
	var b := BattleBuilder.new().map(["........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(6, 0)).with_stats({StatIds.SPEED: 7}) \
		.unit(2, Vector2i(7, 0)).with_stats({StatIds.SPEED: 5})
	state = b.build()
	services.turns.start_battle(state)
	_kill(2)
	_end_turn()
	assert_eq(state.turns.active_id(), 3, "unit 2 died before its turn and is skipped")


func test_speed_changes_take_effect_next_round() -> void:
	services.turns.start_battle(state)
	var haste := services.stat_changes.new_modifier(state,
		StatModifierDef.create(StatIds.SPEED, StatModifier.Kind.ADD, 10), &"haste")
	services.stat_changes.add_modifier(state.unit(2), haste)
	_end_turn()
	assert_eq(state.turns.active_id(), 1, "the order is fixed for the round")
	_end_turn()
	var events := _end_turn()
	var round_two := events[2] as RoundStartedEvent
	assert_eq(round_two.order[0], 2)


func test_energy_regenerates_at_turn_start() -> void:
	state = BattleBuilder.new().map(["........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9, StatIds.MAX_ENERGY: 10, StatIds.ENERGY_REGEN: 3}) \
		.unit(2, Vector2i(6, 0)).build()
	var energy := state.unit(1).pools.pool(&"energy")
	energy.spend(5)
	var events := services.turns.start_battle(state)
	var pool_event: UnitPoolChangedEvent = null
	for e in events:
		if e is UnitPoolChangedEvent:
			pool_event = e
	assert_not_null(pool_event)
	assert_eq(pool_event.unit_id, 1)
	assert_eq(pool_event.pool_id, &"energy")
	assert_eq(pool_event.current, 8)
	assert_eq(energy.current, 8)


func test_already_decided_scenario_ends_at_once() -> void:
	state = BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(1, Vector2i(2, 0)).build()
	var events := services.turns.start_battle(state)
	assert_eq(_types(events), [BattleStartedEvent.TYPE, BattleEndedEvent.TYPE])
	assert_true(state.is_over())
	assert_eq(state.outcome.winner_sides, PackedInt32Array([1]))
	assert_false(state.turns.has_started())


func test_actor_dying_at_turn_start_ends_its_turn() -> void:
	var killer := _KillOnStart.new(1)
	var sequencer := TurnSequencer.new(VictoryRules.new().register(LastAllianceStanding.new())) \
		.register_start_step(killer)
	state = BattleBuilder.new().map(["........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(1, Vector2i(1, 0)).with_stats({StatIds.SPEED: 7}) \
		.unit(2, Vector2i(6, 0)).with_stats({StatIds.SPEED: 5}).build()
	var events := sequencer.start_battle(state)
	assert_eq(_types(events), [BattleStartedEvent.TYPE, RoundStartedEvent.TYPE, TurnStartedEvent.TYPE,
		TurnEndedEvent.TYPE, TurnStartedEvent.TYPE])
	assert_eq(state.turns.active_id(), 2)


## Test step: kills one unit when its turn starts (stands in for poison, a future trigger).
class _KillOnStart:
	extends TurnStartStep

	var victim_id: int

	func _init(p_victim_id: int) -> void:
		victim_id = p_victim_id

	func run(state: BattleState, unit: BattleUnit) -> Array[BattleEvent]:
		if unit.id == victim_id:
			unit.health.take_damage(1000000, unit.stats.value(StatIds.HP))
			state.kill_unit(unit)
		return []
