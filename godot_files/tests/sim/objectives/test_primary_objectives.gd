extends GutTest
## Primary objectives and VP scoring (docs/design/objectives-and-victory.md §2, §3 kill credit, §3.2):
## "Destroy the enemy" scores per hostile stack the side itself destroys, at once; "Take and hold" scores per
## site its alliance owns at each round end. Each scoring fires victory_points_scored. Everything goes
## through the engine.

const VP := &"victory_points_scored"

var services: BattleServices
var destroy := DestroyUnitsObjective.create(&"destroy_enemy", "Destroy the enemy", 10)
var take := HoldSitesObjective.create(&"take_sites", "Take and hold", 5)


func _engine_for(builder: BattleBuilder) -> BattleState:
	services = BattleServices.create_default(builder.rules())
	var state := builder.build()
	services.engine.start_battle(state)
	return state


func _submit(state: BattleState, order: BattleOrder) -> OrderResult:
	var r := services.engine.submit(state, order)
	assert_true(r.is_ok(), "order %s: %s" % [order.to_dict(), r.message])
	return r


## Ends turns until a round ends; returns the events of the submit that ended it.
func _finish_round(state: BattleState) -> Array[BattleEvent]:
	for _i in 20:
		var r := _submit(state, EndTurnOrder.new(state.turns.active_id()))
		if _types(r.events).has(RoundEndedEvent.TYPE):
			return r.events
	fail_test("the round never ended")
	return []


static func _strike(state: BattleState, side: int, target_id: int, ability_id: StringName = &"strike") -> UseAbilityOrder:
	return UseAbilityOrder.new(state.commander_of(side).id, ability_id, AbilityTarget.unit(target_id))


## A commander skill that kills any unit (friend or foe) outright.
static func _execute() -> AbilityDef:
	var targeting := AbilityFixtures.unit_targeting(TargetFilter.Relation.ANY)
	var ops: Array[AbilityOperation] = [AbilityFixtures.deal_damage(AbilityFixtures.formula(1_000_000), true)]
	return AbilityFixtures.active(&"execute", targeting, ops, [], false)


static func _types(events: Array[BattleEvent]) -> Array[StringName]:
	var out: Array[StringName] = []
	for e in events:
		out.append(e.event_type())
	return out


static func _scored(events: Array[BattleEvent]) -> Array[VictoryPointsScoredEvent]:
	var out: Array[VictoryPointsScoredEvent] = []
	for e in events:
		if e is VictoryPointsScoredEvent:
			out.append(e as VictoryPointsScoredEvent)
	return out


## [side, amount, objective_id, mission_id, side_total, alliance_total]
static func _fields(e: VictoryPointsScoredEvent) -> Array:
	return [e.side, e.amount, e.objective_id, e.mission_id, e.side_total, e.alliance_total]


static func _died(events: Array[BattleEvent], unit_id: int) -> UnitDiedEvent:
	for e in events:
		if e is UnitDiedEvent and (e as UnitDiedEvent).unit_id == unit_id:
			return e as UnitDiedEvent
	return null


# --- Destroy the enemy: kill credit (Review Focus 2) ---------------------------------------------------

## Side 1 ("destroy") with a Strike commander (24 damage). Unit 1 (side 1) at (0, 0); unit 2 (side 2, 1 × 10 HP)
## at (7, 0); unit 3 (side 2, 4 × 50 HP) at (7, 1) keeps the battle going. Commander 4 acts first.
func _strike_battle() -> BattleState:
	return _engine_for(BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 0)).with_stats({StatIds.HP: 10}) \
		.unit(2, Vector2i(7, 1)).with_stats({StatIds.HP: 50}).count(4) \
		.commander(1, {CommanderStatIds.SPEED: 10, CommanderStatIds.MAGIC: 3, CommanderStatIds.MAX_TACTICS_POINTS: 10},
			[AbilityFixtures.strike()] as Array[AbilityDef]) \
		.primary(1, destroy))


func test_a_commander_skill_kill_scores_for_its_side() -> void:
	var state := _strike_battle()
	var r := _submit(state, _strike(state, 1, 2))
	var died := _died(r.events, 2)
	assert_not_null(died, "setup: Strike kills unit 2")
	assert_eq(died.killer_id, state.commander_of(1).id, "setup: the commander is the killer")
	var scored := _scored(r.events)
	assert_eq(scored.size(), 1)
	assert_eq(_fields(scored[0]), [1, 10, &"destroy_enemy", 1, 10, 10])
	assert_eq(scored[0].cause, &"objectives:missions", "produced by the objective mission listener")
	assert_gt(r.events.find(scored[0]), r.events.find(died), "after unit_died")
	assert_eq(state.objectives.side_vp(1), 10)


func test_a_units_attack_kill_scores_for_its_side() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9, StatIds.ATTACK: 20}) \
		.unit(2, Vector2i(1, 0)).with_stats({StatIds.HP: 1}) \
		.unit(2, Vector2i(7, 1)).with_stats({StatIds.HP: 50}).count(4) \
		.primary(1, destroy))
	var r := _submit(state, AttackOrder.new(1, 2))
	assert_not_null(_died(r.events, 2), "setup: the attack kills unit 2")
	var scored := _scored(r.events)
	assert_eq(scored.size(), 1)
	assert_eq(_fields(scored[0]), [1, 10, &"destroy_enemy", 1, 10, 10])


func test_each_kill_scores_again_and_totals_accumulate() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 0)).with_stats({StatIds.HP: 10}) \
		.unit(2, Vector2i(6, 0)).with_stats({StatIds.HP: 10}) \
		.unit(2, Vector2i(7, 1)).with_stats({StatIds.HP: 50}).count(4) \
		.commander(1, {CommanderStatIds.SPEED: 10, CommanderStatIds.MAGIC: 3, CommanderStatIds.MAX_TACTICS_POINTS: 10},
			[AbilityFixtures.strike()] as Array[AbilityDef]) \
		.primary(1, destroy))
	_submit(state, _strike(state, 1, 2))
	var r := _submit(state, _strike(state, 1, 3))
	var scored := _scored(r.events)
	assert_eq(scored.size(), 1)
	assert_eq(_fields(scored[0]), [1, 10, &"destroy_enemy", 1, 20, 20], "side_total and alliance_total grow")


## Sides 1 and 3 allied against 2. Unit 1 (side 1), unit 2 (side 3), unit 3 (side 2, 1 × 10 HP, the victim),
## unit 4 (side 2, 4 × 50 HP). Side 3's Strike commander (id 6) acts first; side 1 has a commander too (id 5).
func _allied_kill_battle(side_3_primary: ObjectiveDef) -> BattleState:
	var builder := BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(3, Vector2i(0, 1)) \
		.unit(2, Vector2i(7, 0)).with_stats({StatIds.HP: 10}) \
		.unit(2, Vector2i(7, 1)).with_stats({StatIds.HP: 50}).count(4) \
		.commander(1) \
		.commander(3, {CommanderStatIds.SPEED: 10, CommanderStatIds.MAGIC: 3, CommanderStatIds.MAX_TACTICS_POINTS: 10},
			[AbilityFixtures.strike()] as Array[AbilityDef]) \
		.alliance([1, 3]) \
		.primary(1, destroy)
	if side_3_primary != null:
		builder.primary(3, side_3_primary)
	return _engine_for(builder)


func test_an_allys_kill_scores_for_the_ally_not_for_you() -> void:
	var state := _allied_kill_battle(destroy)
	assert_eq(state.turns.active_id(), state.commander_of(3).id, "setup: side 3's commander acts first")
	var r := _submit(state, _strike(state, 3, 3))
	assert_not_null(_died(r.events, 3), "setup: Strike kills unit 3")
	var scored := _scored(r.events)
	assert_eq(scored.size(), 1, "only the killer's side scores")
	assert_eq(_fields(scored[0]), [3, 10, &"destroy_enemy", 2, 10, 10], "side 3's primary is mission 2")
	assert_eq(state.objectives.side_vp(1), 0)
	assert_eq(state.objectives.side_vp(3), 10)
	assert_eq(state.objectives.alliance_vp(state.relations, 1), 10, "the alliance total includes the ally's VP")


func test_an_allys_kill_scores_nothing_when_the_ally_has_no_destroy_primary() -> void:
	var state := _allied_kill_battle(null)
	var r := _submit(state, _strike(state, 3, 3))
	assert_not_null(_died(r.events, 3), "setup: Strike kills unit 3")
	assert_eq(_scored(r.events).size(), 0)
	assert_eq(state.objectives.side_vp(1), 0)
	assert_eq(state.objectives.side_vp(3), 0)


## Sides 1 and 3 allied against 2; side 1 ("destroy") has an Execute commander (id 7) that can hit anyone.
## Unit 1 (side 1), unit 2 (side 1, victim), unit 3 (side 3, victim), unit 4 (side 3), units 5 and 6 (side 2).
func _friendly_fire_battle() -> BattleState:
	return _engine_for(BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(1, Vector2i(1, 0)) \
		.unit(3, Vector2i(0, 1)) \
		.unit(3, Vector2i(1, 1)) \
		.unit(2, Vector2i(7, 0)) \
		.unit(2, Vector2i(7, 1)) \
		.commander(1, {CommanderStatIds.SPEED: 10}, [_execute()] as Array[AbilityDef]) \
		.alliance([1, 3]) \
		.primary(1, destroy).primary(3, destroy))


func test_a_friendly_fire_kill_scores_nothing() -> void:
	var state := _friendly_fire_battle()
	var own := _submit(state, _strike(state, 1, 2, &"execute"))
	assert_not_null(_died(own.events, 2), "setup: side 1 kills its own unit 2")
	assert_eq(_scored(own.events).size(), 0, "own unit: not hostile")
	var ally := _submit(state, _strike(state, 1, 3, &"execute"))
	assert_not_null(_died(ally.events, 3), "setup: side 1 kills side 3's unit 3")
	assert_eq(_scored(ally.events).size(), 0, "an ally's unit is not hostile, for side 1 or side 3")
	assert_eq(state.objectives.side_vp(1), 0)
	assert_eq(state.objectives.side_vp(3), 0)


func test_only_a_hostile_victim_scores() -> void:
	var state := _friendly_fire_battle()
	var r := _submit(state, _strike(state, 1, 5, &"execute"))
	assert_not_null(_died(r.events, 5), "setup: side 1 kills side 2's unit 5")
	var scored := _scored(r.events)
	assert_eq(scored.size(), 1, "the same skill on a hostile stack scores")
	assert_eq(_fields(scored[0]), [1, 10, &"destroy_enemy", 1, 10, 10])


## A trap: when any unit moves, `_victim` takes lethal flat damage from `_source` (0 = no source).
class TrapAction:
	extends TriggerAction

	var _victim: int
	var _source: int

	func _init(victim: int, source: int) -> void:
		_victim = victim
		_source = source

	func run(state: BattleState, _context: ConditionContext, trigger_services: TriggerServices) -> Array[BattleEvent]:
		var target := state.unit(_victim)
		if target == null:
			return []
		var source: BattleActor = null
		if _source != 0:
			source = state.unit(_source) if state.unit(_source) != null else state.corpse(_source)
		var request := DamageRequest.new(source, target)
		request.flat_amount = 1_000_000
		request.ignores_defence = true
		return trigger_services.damage.deal(state, request)


## Unit 1 (side 1, dead before the battle's first move), unit 2 (side 1, the mover), unit 3 (side 2, the trap's
## victim), unit 4 (side 2). Side 1 plays "destroy". The trap fires on unit 2's move.
func _trap_battle(source: int) -> BattleState:
	var state := _engine_for(BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(1, Vector2i(0, 1)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(7, 0)) \
		.unit(2, Vector2i(7, 1)) \
		.primary(1, destroy))
	var kill := DamageRequest.new(null, state.unit(1))
	kill.flat_amount = 1_000_000
	kill.ignores_defence = true
	services.damage.deal(state, kill)
	assert_not_null(state.corpse(1), "setup: unit 1 is a corpse")
	TriggerFixtures.install(services, state, TriggerListener.new(&"test:trap", UnitMovedEvent.TYPE, TrapAction.new(3, source)))
	return state


func test_a_death_with_no_killer_scores_nothing() -> void:
	var state := _trap_battle(0)
	var r := _submit(state, MoveOrder.new(2, [Vector2i(1, 1)]))
	var died := _died(r.events, 3)
	assert_not_null(died, "setup: the trap kills unit 3")
	assert_eq(died.killer_id, UnitDiedEvent.NO_KILLER, "setup: no killer")
	assert_eq(_scored(r.events).size(), 0)
	assert_eq(state.objectives.side_vp(1), 0)


func test_a_dead_units_kill_still_scores_for_its_side() -> void:
	var state := _trap_battle(1)
	var r := _submit(state, MoveOrder.new(2, [Vector2i(1, 1)]))
	var died := _died(r.events, 3)
	assert_not_null(died, "setup: the trap kills unit 3")
	assert_eq(died.killer_id, 1, "setup: the corpse of unit 1 is the killer")
	var scored := _scored(r.events)
	assert_eq(scored.size(), 1)
	assert_eq(_fields(scored[0]), [1, 10, &"destroy_enemy", 1, 10, 10])


## Three hostile sides. Side 1 ("destroy") is wiped out, then a unit_died credits its dead unit 1 with a kill of
## side 2's unit 2: a side no longer in the battle scores nothing (§2).
func test_a_side_no_longer_in_the_battle_scores_no_kill() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 0)) \
		.unit(2, Vector2i(7, 1)) \
		.unit(3, Vector2i(4, 1)) \
		.primary(1, destroy))
	_kill_outright(state, 1)
	_kill_outright(state, 2)
	assert_false(state.side_in_battle(1), "setup: side 1 is out of the battle")
	var events := services.objectives.on_event(state, UnitDiedEvent.new(2, 1))
	assert_eq(_scored(events).size(), 0)
	assert_eq(state.objectives.side_vp(1), 0)


## Kills the unit with no killer and no events through the trigger queue (test setup only).
func _kill_outright(state: BattleState, unit_id: int) -> void:
	var request := DamageRequest.new(null, state.unit(unit_id))
	request.flat_amount = 1_000_000
	request.ignores_defence = true
	services.damage.deal(state, request)
	assert_not_null(state.corpse(unit_id), "setup: unit %d is a corpse" % unit_id)


# --- Take and hold: round-end site VP ------------------------------------------------------------------

## Map 8 × 3. Unit 1 (side 1, speed 9) starts on site a at (0, 0); unit 2 (side 2, speed 1) at (7, 2).
func _hold_battle() -> BattleState:
	return _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(7, 2)).with_stats({StatIds.SPEED: 1}) \
		.site(&"a", Vector2i(0, 0)).site(&"b", Vector2i(4, 1)) \
		.primary(1, take))


func test_a_held_site_scores_at_round_end_between_round_ended_and_round_started() -> void:
	var state := _hold_battle()
	assert_eq(state.objectives.owner_side(&"a"), 1, "setup: captured at battle start")
	var events := _finish_round(state)
	var scored := _scored(events)
	assert_eq(scored.size(), 1)
	assert_eq(_fields(scored[0]), [1, 5, &"take_sites", 1, 5, 5], "one site (b is unowned)")
	assert_eq(scored[0].cause, &"", "a direct result of the turn flow")
	var types := _types(events)
	var at := events.find(scored[0])
	assert_gt(at, types.find(RoundEndedEvent.TYPE), "after round_ended")
	assert_lt(at, types.find(RoundStartedEvent.TYPE), "before the next round_started")
	assert_eq(state.objectives.side_vp(1), 5)


func test_site_vp_is_scored_again_every_round() -> void:
	var state := _hold_battle()
	_finish_round(state)
	var scored := _scored(_finish_round(state))
	assert_eq(scored.size(), 1)
	assert_eq(_fields(scored[0]), [1, 5, &"take_sites", 1, 10, 10])


func test_no_site_vp_before_the_round_ends() -> void:
	var state := _hold_battle()
	var r := _submit(state, EndTurnOrder.new(state.turns.active_id()))
	assert_false(_types(r.events).has(RoundEndedEvent.TYPE), "setup: the round goes on")
	assert_eq(_scored(r.events).size(), 0)
	assert_eq(state.objectives.side_vp(1), 0)


## Sides 1 and 3 ("take and hold") allied against side 2 ("destroy"). Each starts on one site: a (side 1),
## b (side 3), c (side 2); d is unowned.
func _allied_hold_battle() -> BattleState:
	return _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 2)) \
		.unit(3, Vector2i(0, 2)) \
		.site(&"a", Vector2i(0, 0)).site(&"b", Vector2i(0, 2)).site(&"c", Vector2i(7, 2)).site(&"d", Vector2i(4, 1)) \
		.alliance([1, 3]) \
		.primary(1, take).primary(2, destroy).primary(3, take))


func test_two_allied_take_armies_both_score_for_the_alliances_sites() -> void:
	var state := _allied_hold_battle()
	assert_eq([state.objectives.owner_side(&"a"), state.objectives.owner_side(&"b"),
		state.objectives.owner_side(&"c"), state.objectives.owner_side(&"d")], [1, 3, 2, 0], "setup")
	var scored := _scored(_finish_round(state))
	assert_eq(scored.size(), 2, "by ascending side; side 2 plays destroy")
	assert_eq(_fields(scored[0]), [1, 10, &"take_sites", 1, 10, 10], "a and b: the alliance owns both")
	assert_eq(_fields(scored[1]), [3, 10, &"take_sites", 3, 10, 20], "the alliance total is the sum")
	assert_eq(state.objectives.alliance_vp(state.relations, 3), 20)


func test_a_destroy_army_earns_no_site_vp() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 2)) \
		.site(&"a", Vector2i(7, 2)).site(&"b", Vector2i(4, 1)) \
		.primary(2, destroy))
	assert_eq(state.objectives.owner_side(&"a"), 2, "setup: side 2 owns a")
	assert_eq(_scored(_finish_round(state)).size(), 0)
	assert_eq(state.objectives.side_vp(2), 0)


## Three hostile sides. Side 1 ("take") starts on site a; side 3's Execute commander (id 4, acts first) destroys
## side 1's only unit. Side 1 still owns a (sticky), but a side no longer in the battle scores nothing (§3.2).
func test_a_side_no_longer_in_the_battle_scores_nothing_at_round_end() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 2)) \
		.unit(3, Vector2i(7, 0)) \
		.commander(3, {CommanderStatIds.SPEED: 10}, [_execute()] as Array[AbilityDef]) \
		.site(&"a", Vector2i(0, 0)) \
		.primary(1, take))
	assert_eq(state.objectives.owner_side(&"a"), 1, "setup: captured at battle start")
	assert_eq(state.turns.active_id(), state.commander_of(3).id, "setup: side 3's commander acts first")
	_submit(state, _strike(state, 3, 1, &"execute"))
	assert_false(state.side_in_battle(1), "setup: side 1 is out of the battle")
	var events := _finish_round(state)
	assert_eq(_scored(events).size(), 0)
	assert_eq(state.objectives.side_vp(1), 0)
	assert_eq(state.objectives.owner_side(&"a"), 1, "the site stays side 1's")


# --- Listener order --------------------------------------------------------------------------------------

## A test-only kind reacting to unit_moved: scores when its side owns site a. It only scores on a move onto
## a if the capture listener ran first.
class OwnsAfterMove:
	extends ObjectiveDef

	func reacts_to() -> Array[StringName]:
		return [UnitMovedEvent.TYPE]

	func on_event(ctx: RefCounted, mission: RefCounted, _event: BattleEvent) -> int:
		var c := ctx as ObjectiveContext
		return vp if c.state.objectives.owner_side(&"a") == (mission as Mission).side else 0


func test_the_capture_listener_runs_before_the_mission_listener() -> void:
	var def := OwnsAfterMove.new()
	def.id = &"owns_after_move"
	def.vp = 3
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(7, 2)).with_stats({StatIds.SPEED: 1}) \
		.site(&"a", Vector2i(2, 0)) \
		.primary(1, def))
	var r := _submit(state, MoveOrder.new(1, [Vector2i(1, 0), Vector2i(2, 0)]))
	assert_eq(_types(r.events), [UnitMovedEvent.TYPE, &"site_captured", VP])
	assert_eq(_fields(_scored(r.events)[0]), [1, 3, &"owns_after_move", 1, 3, 3])


# --- Without primaries ---------------------------------------------------------------------------------

func test_sites_without_primaries_score_nothing() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 2)) \
		.site(&"a", Vector2i(0, 0)))
	assert_eq(_scored(_finish_round(state)).size(), 0)
	assert_eq(state.objectives.side_vp(1), 0)


# --- Serialization ---------------------------------------------------------------------------------------

func test_victory_points_scored_round_trips() -> void:
	var codec := BattleEventCodec.create_default()
	var e := VictoryPointsScoredEvent.new(3, 10, &"take_sites", 4, 25, 40)
	var r := codec.decode(JSON.parse_string(JSON.stringify(e.to_dict())))
	assert_true(r.is_ok(), str(r.errors))
	var back := r.value as VictoryPointsScoredEvent
	assert_eq(_fields(back), [3, 10, &"take_sites", 4, 25, 40])
	assert_eq(back.event_type(), VP)
