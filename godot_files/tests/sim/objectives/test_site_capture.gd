extends GutTest
## Site capture (docs/design/objectives-and-victory.md §3.1): a unit captures a site when its footprint covers
## the site's tile at the end of a move, when it is revived onto it, or when it starts the battle on it.
## Sticky; site_captured fires only when the owner changes. Everything goes through the engine.

const CAPTURE := &"site_captured"

var services: BattleServices


func _engine_for(builder: BattleBuilder) -> BattleState:
	services = BattleServices.create_default(builder.rules())
	return builder.build()


func _submit(state: BattleState, order: BattleOrder) -> OrderResult:
	var r := services.engine.submit(state, order)
	assert_true(r.is_ok(), "setup order %s: %s" % [order.to_dict(), r.message])
	return r


func _end_turn(state: BattleState) -> OrderResult:
	return _submit(state, EndTurnOrder.new(state.turns.active_id()))


static func _types(events: Array[BattleEvent]) -> Array[StringName]:
	var out: Array[StringName] = []
	for e in events:
		out.append(e.event_type())
	return out


static func _captures(events: Array[BattleEvent]) -> Array[SiteCapturedEvent]:
	var out: Array[SiteCapturedEvent] = []
	for e in events:
		if e is SiteCapturedEvent:
			out.append(e as SiteCapturedEvent)
	return out


static func _fields(e: SiteCapturedEvent) -> Array:
	return [e.site_id, e.side, e.previous_side, e.unit_id]


## Map 8 × 3, site a at (2, 0). Unit 1 (side 1, speed 9) at (0, 0); unit 2 (side 2, speed 1) at (7, 2).
func _duel() -> BattleState:
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(7, 2)).with_stats({StatIds.SPEED: 1}) \
		.site(&"a", Vector2i(2, 0), "A"))
	services.engine.start_battle(state)
	return state


# --- End of a move ----------------------------------------------------------------------------------

func test_ending_a_move_on_the_tile_captures_it() -> void:
	var state := _duel()
	var r := _submit(state, MoveOrder.new(1, [Vector2i(1, 0), Vector2i(2, 0)]))
	var captures := _captures(r.events)
	assert_eq(captures.size(), 1)
	assert_eq(_fields(captures[0]), [&"a", 1, 0, 1])
	assert_eq(captures[0].cause, &"objectives:capture", "produced by the objective capture listener")
	assert_gt(r.events.find(captures[0]), _types(r.events).find(UnitMovedEvent.TYPE), "after unit_moved")
	assert_eq(state.objectives.owner_side(&"a"), 1)


func test_the_move_of_a_move_then_attack_captures_before_the_attack() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(3, 0)).with_stats({StatIds.SPEED: 1, StatIds.HP: 1000}) \
		.site(&"a", Vector2i(2, 0), "A"))
	services.engine.start_battle(state)
	var r := _submit(state, AttackOrder.new(1, 2, [Vector2i(1, 0), Vector2i(2, 0)]))
	assert_eq(_types(r.events).slice(0, 4), [UnitMovedEvent.TYPE, CAPTURE, AttackEvent.TYPE, DamageDealtEvent.TYPE],
		"the move stage's capture comes between unit_moved and the attack")
	assert_eq(_fields(_captures(r.events)[0]), [&"a", 1, 0, 1])
	assert_eq(state.objectives.owner_side(&"a"), 1)


func test_passing_through_the_tile_does_not_capture_it() -> void:
	var state := _duel()
	var r := _submit(state, MoveOrder.new(1, [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]))
	assert_eq(_captures(r.events).size(), 0)
	assert_eq(state.objectives.owner_side(&"a"), 0)


func test_the_site_stays_owned_after_the_unit_leaves() -> void:
	var state := _duel()
	_submit(state, MoveOrder.new(1, [Vector2i(1, 0), Vector2i(2, 0)]))
	_end_turn(state)
	_end_turn(state)
	var r := _submit(state, MoveOrder.new(1, [Vector2i(3, 0)]))
	assert_eq(_captures(r.events).size(), 0)
	assert_eq(state.objectives.owner_side(&"a"), 1, "sticky")


func test_re_entering_an_own_site_emits_nothing() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(7, 2)).with_stats({StatIds.SPEED: 1}) \
		.site(&"a", Vector2i(0, 0)))
	services.engine.start_battle(state)
	assert_eq(state.objectives.owner_side(&"a"), 1, "setup: captured at battle start")
	var r := _submit(state, MoveOrder.new(1, [Vector2i(1, 0), Vector2i(0, 0)]))
	assert_eq(_types(r.events).count(CAPTURE), 0)
	assert_eq(state.objectives.owner_side(&"a"), 1)


func test_an_enemy_recaptures_the_site() -> void:
	# Unit 1 (side 1) starts on a, steps off; unit 2 (side 2) moves onto it.
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(3, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(6, 0)).with_stats({StatIds.SPEED: 1}) \
		.site(&"a", Vector2i(3, 0)))
	services.engine.start_battle(state)
	assert_eq(state.objectives.owner_side(&"a"), 1, "setup")
	_submit(state, MoveOrder.new(1, [Vector2i(2, 1), Vector2i(1, 2)]))
	_end_turn(state)
	var r := _submit(state, MoveOrder.new(2, [Vector2i(5, 0), Vector2i(4, 0), Vector2i(3, 0)]))
	var captures := _captures(r.events)
	assert_eq(captures.size(), 1)
	assert_eq(_fields(captures[0]), [&"a", 2, 1, 2], "previous_side is the old owner")
	assert_eq(state.objectives.owner_side(&"a"), 2)


func test_an_allys_unit_takes_the_site_over_for_its_own_side() -> void:
	# Sides 1 and 3 allied against 2. Unit 1 (side 1) starts on a and steps off; unit 2 (side 3) moves on.
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(3, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(3, Vector2i(5, 0)).with_stats({StatIds.SPEED: 5}) \
		.unit(2, Vector2i(7, 2)).with_stats({StatIds.SPEED: 1}) \
		.alliance([1, 3]) \
		.site(&"a", Vector2i(3, 0)))
	services.engine.start_battle(state)
	assert_eq(state.objectives.owner_side(&"a"), 1, "setup")
	_submit(state, MoveOrder.new(1, [Vector2i(2, 0), Vector2i(1, 0)]))
	_end_turn(state)
	var r := _submit(state, MoveOrder.new(2, [Vector2i(4, 0), Vector2i(3, 0)]))
	var captures := _captures(r.events)
	assert_eq(captures.size(), 1, "an ally's takeover still fires site_captured")
	assert_eq(_fields(captures[0]), [&"a", 3, 1, 2])
	assert_eq(state.objectives.owner_side(&"a"), 3, "owned by the ally's side now")


func test_a_2x2_unit_whose_footprint_covers_the_tile_captures_it() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0), 2).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(7, 2)).with_stats({StatIds.SPEED: 1}) \
		.site(&"a", Vector2i(3, 1)))
	services.engine.start_battle(state)
	var r := _submit(state, MoveOrder.new(1, [Vector2i(1, 0), Vector2i(2, 0)]))
	var captures := _captures(r.events)
	assert_eq(captures.size(), 1, "anchor (2, 0) covers (3, 1)")
	assert_eq(_fields(captures[0]), [&"a", 1, 0, 1])
	assert_eq(state.objectives.owner_side(&"a"), 1)


# --- Revive -------------------------------------------------------------------------------------------

## The map of test_resurrect.gd's "nearest free anchor" case: unit 1 dies at (2, 1), unit 4 stands on its
## cells, so Resurrect brings it back at (3, 0), where site a is.
##   . W 2 a . . . .
##   . . 1 . . . . .
##   . . . . . 4 . 3
func test_reviving_onto_the_tile_captures_it() -> void:
	var abilities: Array[AbilityDef] = [AbilityFixtures.resurrect()]
	var state := _engine_for(BattleBuilder.new().map([".W......", "........", "........"]) \
		.unit(1, Vector2i(2, 1)).with_stats({StatIds.SPEED: 5, StatIds.HP: 10}).count(8) \
		.unit(1, Vector2i(2, 0)).with_stats({StatIds.SPEED: 3}) \
		.unit(2, Vector2i(7, 2)).with_stats({StatIds.SPEED: 1}) \
		.unit(1, Vector2i(5, 2)).with_stats({StatIds.SPEED: 2}) \
		.commander(1, {CommanderStatIds.SPEED: 10, CommanderStatIds.MAX_TACTICS_POINTS: 30, CommanderStatIds.MAGIC: 3}, abilities) \
		.site(&"a", Vector2i(3, 0)))
	services.engine.start_battle(state)
	var request := DamageRequest.new(null, state.unit(1))
	request.flat_amount = 1_000_000
	request.ignores_defence = true
	services.damage.deal(state, request)
	assert_not_null(state.corpse(1), "setup: unit 1 is a corpse")
	state.move_unit(state.unit(4), Vector2i(2, 1))
	var r := _submit(state, UseAbilityOrder.new(state.commander_of(1).id, &"resurrect", AbilityTarget.unit(1)))
	assert_eq(state.unit(1).anchor, Vector2i(3, 0), "setup: revived onto the site")
	var captures := _captures(r.events)
	assert_eq(captures.size(), 1)
	assert_eq(_fields(captures[0]), [&"a", 1, 0, 1])
	assert_gt(r.events.find(captures[0]), _types(r.events).find(UnitRevivedEvent.TYPE), "after unit_revived")
	assert_eq(state.objectives.owner_side(&"a"), 1)


# --- Battle start ---------------------------------------------------------------------------------------

func test_starting_on_the_tile_captures_it_at_battle_start_by_ascending_unit_id() -> void:
	# Unit 1 stands on b, unit 2 on a: unit 1's capture comes first although a sorts before b.
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(7, 2)).with_stats({StatIds.SPEED: 1}) \
		.site(&"a", Vector2i(7, 2)).site(&"b", Vector2i(0, 0)).site(&"c", Vector2i(4, 1)))
	var events := services.engine.start_battle(state)
	var types := _types(events)
	assert_eq(types.slice(0, 4), [BattleStartedEvent.TYPE, CAPTURE, CAPTURE, RoundStartedEvent.TYPE],
		"captures come between battle_started and round_started")
	var captures := _captures(events)
	assert_eq(_fields(captures[0]), [&"b", 1, 0, 1])
	assert_eq(_fields(captures[1]), [&"a", 2, 0, 2])
	assert_eq(state.objectives.owner_side(&"a"), 2)
	assert_eq(state.objectives.owner_side(&"b"), 1)
	assert_eq(state.objectives.owner_side(&"c"), 0, "nobody starts on c")


# --- No objective play --------------------------------------------------------------------------------

func test_a_battle_without_objectives_emits_no_site_events() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(7, 2)).with_stats({StatIds.SPEED: 1}))
	var events := services.engine.start_battle(state)
	assert_eq(_types(events), [BattleStartedEvent.TYPE, RoundStartedEvent.TYPE, TurnStartedEvent.TYPE])
	var r := _submit(state, MoveOrder.new(1, [Vector2i(1, 0), Vector2i(2, 0)]))
	assert_eq(_types(r.events), [UnitMovedEvent.TYPE])


# --- Serialization ------------------------------------------------------------------------------------

func test_site_captured_round_trips() -> void:
	var codec := BattleEventCodec.create_default()
	var e := SiteCapturedEvent.new(&"north_gate", 3, 1, 7)
	var r := codec.decode(JSON.parse_string(JSON.stringify(e.to_dict())))
	assert_true(r.is_ok(), str(r.errors))
	var back := r.value as SiteCapturedEvent
	assert_eq(_fields(back), [&"north_gate", 3, 1, 7])
	assert_eq(back.source_unit_id(), 7)
