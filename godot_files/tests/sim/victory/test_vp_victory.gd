extends GutTest
## VP endings (docs/design/objectives-and-victory.md §1): the VP cap and the round limit, through the engine.

var services: BattleServices


func _engine_for(builder: BattleBuilder) -> BattleState:
	services = BattleServices.create_default(builder.rules())
	var state := builder.build()
	services.engine.start_battle(state)
	return state


func _submit(state: BattleState, order: BattleOrder) -> OrderResult:
	var r := services.engine.submit(state, order)
	assert_true(r.is_ok(), "order %s: %s" % [order.to_dict(), r.message])
	return r


## Ends turns until a round ends or the battle is over; returns the events of the submit that did.
func _finish_round(state: BattleState) -> Array[BattleEvent]:
	for _i in 20:
		var r := _submit(state, EndTurnOrder.new(state.turns.active_id()))
		var types := _types(r.events)
		if types.has(RoundEndedEvent.TYPE) or types.has(BattleEndedEvent.TYPE):
			return r.events
	fail_test("the round never ended")
	return []


static func _strike(state: BattleState, side: int, target_id: int) -> UseAbilityOrder:
	return UseAbilityOrder.new(state.commander_of(side).id, &"strike", AbilityTarget.unit(target_id))


## A commander skill that kills any unit outright, free and not using up the action.
static func _execute() -> AbilityDef:
	var targeting := AbilityFixtures.unit_targeting(TargetFilter.Relation.ANY)
	var ops: Array[AbilityOperation] = [AbilityFixtures.deal_damage(AbilityFixtures.formula(1_000_000), true)]
	return AbilityFixtures.active(&"execute", targeting, ops, [], false)


static func _kill(state: BattleState, side: int, target_id: int) -> UseAbilityOrder:
	return UseAbilityOrder.new(state.commander_of(side).id, &"execute", AbilityTarget.unit(target_id))


static func _types(events: Array[BattleEvent]) -> Array[StringName]:
	var out: Array[StringName] = []
	for e in events:
		out.append(e.event_type())
	return out


static func _ended(events: Array[BattleEvent]) -> BattleEndedEvent:
	for e in events:
		if e is BattleEndedEvent:
			return e as BattleEndedEvent
	return null


const STRIKER := {CommanderStatIds.SPEED: 10, CommanderStatIds.MAGIC: 3, CommanderStatIds.MAX_TACTICS_POINTS: 10}
const DESTROY_ID := &"destroy_enemy"


func _destroy() -> ObjectiveDef:
	return DestroyUnitsObjective.create(DESTROY_ID, "Destroy the enemy", 10)


func _take() -> ObjectiveDef:
	return HoldSitesObjective.create(&"take_sites", "Take and hold", 5)


## Side 1 ("destroy", Strike commander 4, acts first). Unit 1 (side 1); unit 2 (side 2, 1 x 10 HP, dies to
## Strike); unit 3 (side 2, 4 x 50 HP) keeps the battle going.
func _strike_builder() -> BattleBuilder:
	return BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 0)).with_stats({StatIds.HP: 10}) \
		.unit(2, Vector2i(7, 1)).with_stats({StatIds.HP: 50}).count(4) \
		.commander(1, STRIKER, [AbilityFixtures.strike()] as Array[AbilityDef]) \
		.primary(1, _destroy())


# --- The VP cap, mid-turn (Review Focus 3) -----------------------------------------------------------------

func test_a_kill_that_crosses_the_cap_ends_the_battle_in_the_same_submit() -> void:
	var state := _engine_for(_strike_builder().vp_cap(10))
	var r := _submit(state, _strike(state, 1, 2))
	var types := _types(r.events)
	var scored := types.find(VictoryPointsScoredEvent.TYPE)
	var ended := types.find(BattleEndedEvent.TYPE)
	assert_gt(scored, -1, "setup: the kill scored")
	assert_gt(ended, scored, "battle_ended follows the victory_points_scored event")
	var e := _ended(r.events)
	assert_eq(e.reason, &"vp_cap")
	assert_eq(Array(e.winner_sides), [1])
	assert_not_null(state.outcome)
	assert_eq(state.outcome.reason, &"vp_cap")
	assert_eq(ended, types.size() - 1, "nothing runs after battle_ended")
	assert_false(types.has(TurnStartedEvent.TYPE))
	assert_false(types.has(RoundStartedEvent.TYPE))
	var again := services.engine.submit(state, EndTurnOrder.new(state.turns.active_id()))
	assert_false(again.is_ok())
	assert_eq(again.code, OrderResult.Code.BATTLE_OVER)


func test_the_cap_not_reached_plays_on() -> void:
	var state := _engine_for(_strike_builder().vp_cap(11))
	var r := _submit(state, _strike(state, 1, 2))
	assert_null(state.outcome)
	assert_false(_types(r.events).has(BattleEndedEvent.TYPE))


## Sides 1 and 3 allied against 2. Side 3's Strike commander (id 6) acts first and kills unit 3 for 10 VP.
func test_the_winning_alliance_lists_every_side() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(3, Vector2i(0, 1)) \
		.unit(2, Vector2i(7, 0)).with_stats({StatIds.HP: 10}) \
		.unit(2, Vector2i(7, 1)).with_stats({StatIds.HP: 50}).count(4) \
		.commander(1) \
		.commander(3, STRIKER, [AbilityFixtures.strike()] as Array[AbilityDef]) \
		.alliance([1, 3]) \
		.primary(3, _destroy()).vp_cap(10))
	var r := _submit(state, _strike(state, 3, 3))
	var e := _ended(r.events)
	assert_not_null(e)
	assert_eq(e.reason, &"vp_cap")
	assert_eq(Array(e.winner_sides), [1, 3], "side 1 won with the VP its ally scored")
	assert_eq(Array(state.outcome.winner_sides), [1, 3])


func test_last_alliance_standing_decides_first() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 0)).with_stats({StatIds.HP: 10}) \
		.commander(1, STRIKER, [AbilityFixtures.strike()] as Array[AbilityDef]) \
		.primary(1, _destroy()).vp_cap(10))
	var r := _submit(state, _strike(state, 1, 2))
	assert_true(_types(r.events).has(VictoryPointsScoredEvent.TYPE), "setup: the kill crossed the cap")
	assert_eq(_ended(r.events).reason, &"last_alliance_standing")
	assert_eq(Array(_ended(r.events).winner_sides), [1])


## Map 8 × 2, site a at (2, 0). Unit 1 (side 1, speed 9) at (0, 0); unit 2 (side 2, 1000 HP) at (3, 0). The pool
## is "Secure {site}" (15 VP), hand 1, so side 1 holds "Secure a"; the cap is 15. The move stage of a
## move-then-attack onto a completes it: the battle ends there, and the attack never happens (§1).
func test_a_move_that_crosses_the_cap_ends_a_move_then_attack_before_the_attack() -> void:
	var secure := TakeSiteObjective.create(&"secure_site", "Secure {site}", 15)
	var state := _engine_for(BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(3, 0)).with_stats({StatIds.SPEED: 1, StatIds.HP: 1000}) \
		.site(&"a", Vector2i(2, 0)) \
		.secondaries([secure], 1).vp_cap(15))
	assert_eq(state.objectives.hand(1).size(), 1, "setup: side 1 holds Secure a")
	var r := _submit(state, AttackOrder.new(1, 2, [Vector2i(1, 0), Vector2i(2, 0)]))
	assert_eq(_types(r.events), [UnitMovedEvent.TYPE, &"site_captured", VictoryPointsScoredEvent.TYPE,
		&"mission_completed", BattleEndedEvent.TYPE], "nothing after battle_ended: no attack, no damage")
	var e := _ended(r.events)
	assert_eq(e.reason, &"vp_cap")
	assert_eq(Array(e.winner_sides), [1])
	assert_eq(state.unit(1).anchor, Vector2i(2, 0), "the move happened")
	assert_eq(state.unit(2).health.top_hp, 1000, "the attack didn't")


func test_both_endings_off_means_no_vp_ending() -> void:
	var state := _engine_for(_strike_builder())
	var r := _submit(state, _strike(state, 1, 2))
	assert_true(_types(r.events).has(VictoryPointsScoredEvent.TYPE), "setup: VP were scored")
	assert_null(state.outcome)
	var events := _finish_round(state)
	assert_null(state.outcome)
	assert_true(_types(events).has(RoundStartedEvent.TYPE))


# --- The cap reached at round end ----------------------------------------------------------------------

## Map 8 x 3. Unit 1 (side 1) starts on site a at (0, 0); unit 2 (side 2) at (7, 2). Side 1 takes 5 VP per round.
func _hold_builder() -> BattleBuilder:
	return BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(7, 2)).with_stats({StatIds.SPEED: 1}) \
		.site(&"a", Vector2i(0, 0)).site(&"b", Vector2i(4, 1)) \
		.primary(1, _take())


func test_the_cap_reached_by_round_end_scoring_ends_the_battle_before_the_next_round() -> void:
	var state := _engine_for(_hold_builder().vp_cap(5))
	var events := _finish_round(state)
	var types := _types(events)
	assert_gt(types.find(BattleEndedEvent.TYPE), types.find(VictoryPointsScoredEvent.TYPE), "after the round-end VP")
	assert_gt(types.find(VictoryPointsScoredEvent.TYPE), types.find(RoundEndedEvent.TYPE))
	assert_false(types.has(RoundStartedEvent.TYPE), "no next round")
	assert_eq(_ended(events).reason, &"vp_cap")
	assert_eq(Array(_ended(events).winner_sides), [1])


## Sides 1 and 2 each hold one site and score 5 per round: equal totals.
func _symmetric_builder() -> BattleBuilder:
	var take := _take()
	return BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 2)) \
		.site(&"a", Vector2i(0, 0)).site(&"b", Vector2i(7, 2)) \
		.primary(1, take).primary(2, take)


func test_a_tie_at_or_above_the_cap_plays_on() -> void:
	var state := _engine_for(_symmetric_builder().vp_cap(5))
	var events := _finish_round(state)
	assert_eq(state.objectives.side_vp(1), 5)
	assert_eq(state.objectives.side_vp(2), 5)
	assert_null(state.outcome, "two alliances tie at the top: play on")
	assert_false(_types(events).has(BattleEndedEvent.TYPE))
	assert_true(_types(events).has(RoundStartedEvent.TYPE))


func test_a_higher_total_breaks_the_tie_at_the_cap() -> void:
	## Side 1 owns a second site: 10 against 5, both at or above the cap.
	var state := _engine_for(_symmetric_builder().vp_cap(5).unit(1, Vector2i(0, 2)).site(&"c", Vector2i(0, 2)))
	var events := _finish_round(state)
	assert_eq(state.objectives.side_vp(1), 10)
	assert_eq(state.objectives.side_vp(2), 5)
	assert_eq(_ended(events).reason, &"vp_cap")
	assert_eq(Array(_ended(events).winner_sides), [1])


## Three hostile sides. Sides 1 and 2 each start on a site ("take"): 5 · 5 · 0 at round 1's end, a tie at the cap
## (5), so the battle plays on. In round 2 side 3's Execute commander (acts first) destroys side 1's only unit:
## an alliance out of the battle can't win on VP, so side 2 is alone at the cap and wins at once.
func test_an_eliminated_alliance_no_longer_ties_at_the_cap() -> void:
	var take := _take()
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 2)) \
		.unit(3, Vector2i(7, 0)) \
		.commander(3, {CommanderStatIds.SPEED: 10}, [_execute()] as Array[AbilityDef]) \
		.site(&"a", Vector2i(0, 0)).site(&"b", Vector2i(7, 2)) \
		.primary(1, take).primary(2, take).vp_cap(5))
	_finish_round(state)
	assert_null(state.outcome, "setup: a tie at the cap plays on")
	assert_eq([state.objectives.side_vp(1), state.objectives.side_vp(2)], [5, 5], "setup")
	assert_eq(state.turns.active_id(), state.commander_of(3).id, "setup: side 3's commander acts first")
	var r := _submit(state, _kill(state, 3, 1))
	assert_false(state.side_in_battle(1), "setup: side 1 is out of the battle")
	var e := _ended(r.events)
	assert_not_null(e, "the tie is broken: side 1 can't win any more")
	assert_eq(e.reason, &"vp_cap")
	assert_eq(Array(e.winner_sides), [2])


# --- The round limit ---------------------------------------------------------------------------------------

func test_the_round_limit_gives_the_win_to_the_highest_total() -> void:
	var state := _engine_for(_hold_builder().round_limit(2))
	var first := _finish_round(state)
	assert_null(state.outcome, "round 1 of 2")
	assert_true(_types(first).has(RoundStartedEvent.TYPE))
	var events := _finish_round(state)
	var types := _types(events)
	assert_gt(types.find(BattleEndedEvent.TYPE), types.find(VictoryPointsScoredEvent.TYPE), "after round 2's scoring")
	assert_false(types.has(RoundStartedEvent.TYPE))
	assert_eq(_ended(events).reason, &"round_limit")
	assert_eq(Array(_ended(events).winner_sides), [1])
	assert_eq(state.objectives.side_vp(1), 10)


func test_equal_totals_at_the_round_limit_are_a_draw() -> void:
	var state := _engine_for(_symmetric_builder().round_limit(1))
	var events := _finish_round(state)
	var e := _ended(events)
	assert_not_null(e)
	assert_eq(e.reason, &"round_limit")
	assert_true(e.winner_sides.is_empty())
	assert_true(state.outcome.is_draw())


## Three hostile sides. Side 1 ("destroy", Execute commander 5, acts first) destroys side 3's unit 3: 10 VP.
## Side 2's Execute commander 6 (next) destroys side 1's only unit. Side 2 holds site a ("take", 5 VP at round
## end). At the round limit side 1's alliance has the most VP but is out of the battle: side 2 wins.
func test_an_eliminated_alliance_does_not_win_at_the_round_limit() -> void:
	var execute := _execute()
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 2)) \
		.unit(3, Vector2i(7, 0)) \
		.unit(3, Vector2i(6, 0)) \
		.commander(1, {CommanderStatIds.SPEED: 10}, [execute] as Array[AbilityDef]) \
		.commander(2, {CommanderStatIds.SPEED: 9}, [execute] as Array[AbilityDef]) \
		.site(&"a", Vector2i(7, 2)) \
		.primary(1, _destroy()).primary(2, _take()).round_limit(1))
	assert_eq(state.turns.active_id(), state.commander_of(1).id, "setup: side 1's commander acts first")
	_submit(state, _kill(state, 1, 3))
	_submit(state, EndTurnOrder.new(state.turns.active_id()))
	assert_eq(state.turns.active_id(), state.commander_of(2).id, "setup: then side 2's commander")
	_submit(state, _kill(state, 2, 1))
	assert_false(state.side_in_battle(1), "setup: side 1 is out of the battle")
	var events := _finish_round(state)
	assert_eq([state.objectives.side_vp(1), state.objectives.side_vp(2), state.objectives.side_vp(3)], [10, 5, 0],
		"setup: side 1 has the most VP")
	var e := _ended(events)
	assert_not_null(e)
	assert_eq(e.reason, &"round_limit")
	assert_eq(Array(e.winner_sides), [2], "only alliances still in the battle are compared")


func test_the_round_limit_off_plays_on() -> void:
	var state := _engine_for(_hold_builder())
	for _i in 3:
		_finish_round(state)
	assert_null(state.outcome)
