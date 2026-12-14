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


## Three sides, so the battle goes on without side 1. Unit 1 (side 1, speed 2), unit 2 (side 2, speed 9),
## unit 3 (side 3, speed 8), commander 4 (side 1, speed 1). Round 1 order: 2, 3, 1, 4.
func test_commander_of_a_wiped_side_is_skipped() -> void:
	state = BattleBuilder.new().map(["........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 2}) \
		.unit(2, Vector2i(4, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(3, Vector2i(7, 0)).with_stats({StatIds.SPEED: 8}) \
		.commander(1, {CommanderStatIds.SPEED: 1}).build()
	var cid := state.commander_of(1).id
	services.turns.start_battle(state)
	assert_eq(state.turns.order, [2, 3, 1, cid])
	_kill(1)
	_end_turn()
	var events := _end_turn()  # unit 1 and the commander are skipped: the round ends
	assert_false(state.is_over())
	var round_two: RoundStartedEvent = null
	for e in events:
		if e is RoundStartedEvent:
			round_two = e
		if e is TurnStartedEvent:
			assert_ne((e as TurnStartedEvent).actor_id, cid, "no turn for a commander out of the battle")
	assert_not_null(round_two)
	assert_eq(round_two.order, [2, 3])
	assert_false(round_two.order.has(cid), "the commander has left the battle with its side")
	assert_eq(state.turns.active_id(), 2)


## A side with only a commander is out from the start: its commander never enters the round's order, and the
## other sides decide the battle. Sides 1 and 2 have units, side 3 only a commander.
func test_commander_only_side_never_acts_and_does_not_block_victory() -> void:
	state = BattleBuilder.new().map(["........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 5}) \
		.unit(2, Vector2i(6, 0)).with_stats({StatIds.SPEED: 4}) \
		.commander(3, {CommanderStatIds.SPEED: 20}).build()
	var cid := state.commander_of(3).id
	var events := services.turns.start_battle(state)
	var round_one: RoundStartedEvent = null
	for e in events:
		if e is RoundStartedEvent:
			round_one = e
	assert_not_null(round_one)
	assert_false(round_one.order.has(cid), "a commander with no units is out from the start")
	assert_false(state.is_over())
	_kill(2)
	var after := services.turns.after_action(state)
	assert_true(state.is_over(), str(_types(after)))
	assert_eq(state.outcome.winner_sides, PackedInt32Array([1]))


## Test step: kills one unit when its turn starts (stands in for poison, a future trigger).
class _KillOnStart:
	extends TurnStartStep

	var victim_id: int

	func _init(p_victim_id: int) -> void:
		victim_id = p_victim_id

	func run(state: BattleState, actor: BattleActor) -> Array[BattleEvent]:
		var unit := actor as BattleUnit
		if unit != null and unit.id == victim_id:
			unit.health.take_damage(1000000, unit.stats.value(StatIds.HP))
			state.kill_unit(unit)
		return []


func test_commander_actions_per_turn_from_its_catalog() -> void:
	state = BattleBuilder.new().map(["........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 2, StatIds.ACTIONS_PER_TURN: 2}) \
		.unit(2, Vector2i(6, 0)).with_stats({StatIds.SPEED: 1}) \
		.commander(1, {CommanderStatIds.SPEED: 20, CommanderStatIds.ACTIONS_PER_TURN: 3}).build()
	var cid := state.commander_of(1).id
	services.turns.start_battle(state)
	assert_eq(state.turns.active_id(), cid)
	assert_eq(state.turns.actions_allowed, 3)
	_end_turn()
	assert_eq(state.turns.active_id(), 1)
	assert_eq(state.turns.actions_allowed, 2)
	_end_turn()
	assert_eq(state.turns.actions_allowed, 1, "the default")


class _RecordingBattleStart:
	extends BattleStartStep

	var log: Array = []

	func run(state: BattleState) -> Array[BattleEvent]:
		log.append(state.turns.round_number)
		return [TriggerSkippedEvent.new(&"probe", 0)]


class _RecordingRoundEnd:
	extends RoundEndStep

	var log: Array = []

	func run(state: BattleState) -> Array[BattleEvent]:
		log.append(state.turns.round_over)
		return [TriggerSkippedEvent.new(&"probe", 0)]


func test_battle_start_step_runs_once_before_round_one() -> void:
	var step := _RecordingBattleStart.new()
	services.turns.register_battle_start_step(step)
	var events := services.turns.start_battle(state)
	assert_eq(_types(events), [BattleStartedEvent.TYPE, TriggerSkippedEvent.TYPE,
		RoundStartedEvent.TYPE, TurnStartedEvent.TYPE])
	assert_eq(step.log, [0], "ran before round 1 began")


func test_round_end_step_runs_between_round_ended_and_round_started() -> void:
	var step := _RecordingRoundEnd.new()
	services.turns.register_round_end_step(step)
	services.turns.start_battle(state)
	_end_turn()
	_end_turn()
	var events := _end_turn()
	assert_eq(_types(events), [TurnEndedEvent.TYPE, RoundEndedEvent.TYPE, TriggerSkippedEvent.TYPE,
		RoundStartedEvent.TYPE, TurnStartedEvent.TYPE])
	assert_eq(step.log, [true], "round_over is true while the steps run")
	assert_false(state.turns.round_over, "reset by the next round")
