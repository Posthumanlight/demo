extends GutTest
## Secondary missions (docs/design/objectives-and-victory.md §3.3): each side holds a hand dealt from the
## scenario's pool with the battle's random generator; a completed secondary scores once, leaves the hand and is
## replaced at once; impossible missions are discarded at round end and every hand is refilled. Everything goes
## through the engine.

const DEALT := &"mission_dealt"
const COMPLETED := &"mission_completed"
const DISCARDED := &"mission_discarded"
const VP := &"victory_points_scored"

var services: BattleServices
var secure := TakeSiteObjective.create(&"secure_site", "Secure {site}", 15)
var hunt_type := DestroyUnitTypeObjective.create(&"hunt_type", "Destroy an enemy {unit_type}", 20)
var hunt_tag := DestroyTaggedObjective.create(&"hunt_tag", "Destroy an enemy [{tag}]", 15,
	[&"infantry", &"vehicle", &"aircraft"] as Array[StringName])
var take := HoldSitesObjective.create(&"take_sites", "Take and hold", 5)

var trooper := UnitDef.create(&"trooper", {}, [&"infantry"] as Array[StringName])
## A variant: inherits the trooper's tags, but is not a trooper for "Destroy an enemy {unit_type}".
var veteran_trooper := UnitDef.create(&"veteran_trooper", {}, [] as Array[StringName], &"", trooper)
var tank := UnitDef.create(&"tank", {}, [&"vehicle"] as Array[StringName])

## The events of the last start_battle.
var start_events: Array[BattleEvent] = []


func _engine_for(builder: BattleBuilder) -> BattleState:
	services = BattleServices.create_default(builder.rules())
	var state := builder.build()
	start_events = services.engine.start_battle(state)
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


static func _of_type(events: Array[BattleEvent], type: StringName) -> Array[BattleEvent]:
	var out: Array[BattleEvent] = []
	for e in events:
		if e.event_type() == type:
			out.append(e)
	return out


## [id, def, params] for each mission of the side's hand, in id order.
static func _hand(state: BattleState, side: int) -> Array:
	var out := []
	for m in state.objectives.hand(side):
		out.append([m.id, String(m.def_id), m.params])
	return out


## [def, params] without the id, to compare hands across battles.
static func _hand_content(state: BattleState, side: int) -> Array:
	var out := []
	for m in state.objectives.hand(side):
		out.append([String(m.def_id), m.params])
	return out


## The sites of the side's "secure" missions, sorted.
static func _sites_held(state: BattleState, side: int) -> Array[String]:
	var out: Array[String] = []
	for m in state.objectives.hand(side):
		out.append(String(m.params["site"]))
	out.sort()
	return out


static func _find(state: BattleState, side: int, def_id: StringName, key: String, value: String) -> Mission:
	for m in state.objectives.hand(side):
		if m.def_id == def_id and m.params.get(key) == value:
			return m
	return null


# --- Dealing -----------------------------------------------------------------------------------------------

## Map 8 × 3. Unit 1 (side 1, trooper) on site a; side 2: unit 2 (trooper), unit 3 (tank, on site c),
## unit 4 (veteran trooper). Site b is unowned. The full demo pool, hand 2.
func _dealing_builder(seed_value: int) -> BattleBuilder:
	return BattleBuilder.new().map(["........", "........", "........"]) \
		.typed_unit(trooper, 1, Vector2i(0, 0)) \
		.typed_unit(trooper, 2, Vector2i(7, 0)) \
		.typed_unit(tank, 2, Vector2i(7, 2)) \
		.typed_unit(veteran_trooper, 2, Vector2i(6, 1)) \
		.site(&"a", Vector2i(0, 0)).site(&"b", Vector2i(4, 1)).site(&"c", Vector2i(7, 2)) \
		.secondaries([secure, hunt_type, hunt_tag], 2) \
		.with_seed(seed_value)


func test_seed_1_deals_the_pinned_hands() -> void:
	var state := _engine_for(_dealing_builder(1))
	# Side 1's 7 candidates: secure b, c; hunt_type tank, trooper, veteran_trooper; hunt_tag infantry, vehicle.
	# Side 2's 4: secure a, b (c is its own); hunt_type trooper; hunt_tag infantry. One roll per mission dealt.
	# Pinned from an observed run (a change here means the dealing order or the RNG changed).
	assert_eq(_hand(state, 1), [
		[1, "hunt_tag", {"tag": "vehicle"}],
		[2, "secure_site", {"site": "b"}],
	])
	assert_eq(_hand(state, 2), [
		[3, "secure_site", {"site": "b"}],
		[4, "hunt_type", {"unit_type": "trooper"}],
	])
	assert_eq(state.random.draws, 4, "one roll per mission dealt")
	var dealt := _of_type(start_events, DEALT)
	assert_eq(dealt.size(), 4)
	var first := dealt[0] as MissionDealtEvent
	assert_eq([first.side, first.mission], [1, {"id": 1, "def": "hunt_tag", "side": 1, "params": {"tag": "vehicle"}}])
	assert_eq((dealt[3] as MissionDealtEvent).side, 2, "sides in ascending order")
	var types := _types(start_events)
	assert_gt(types.find(DEALT), types.rfind(&"site_captured"), "dealt after the battle-start captures")
	assert_lt(types.rfind(DEALT), types.find(RoundStartedEvent.TYPE), "dealt before round 1")


func test_the_same_seed_deals_the_same_hands_and_another_seed_different_ones() -> void:
	var one := _engine_for(_dealing_builder(1))
	var again := _engine_for(_dealing_builder(1))
	var other := _engine_for(_dealing_builder(7))
	for side in [1, 2]:
		assert_eq(_hand(again, side), _hand(one, side), "side %d: same seed, same hand" % side)
	assert_ne([_hand_content(other, 1), _hand_content(other, 2)], [_hand_content(one, 1), _hand_content(one, 2)],
		"another seed deals other hands")


func test_a_hand_never_holds_two_identical_missions() -> void:
	for seed_value in range(1, 31):
		var state := _engine_for(_dealing_builder(seed_value))
		for side in [1, 2]:
			var content := _hand_content(state, side)
			assert_eq(content.size(), 2, "seed %d side %d: a full hand" % [seed_value, side])
			assert_ne(content[0], content[1], "seed %d side %d: no duplicate" % [seed_value, side])


func test_an_owned_site_is_never_dealt_to_its_owner() -> void:
	for seed_value in range(1, 21):
		var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
			.unit(1, Vector2i(0, 0)) \
			.unit(2, Vector2i(7, 2)) \
			.site(&"a", Vector2i(0, 0)).site(&"b", Vector2i(4, 1)).site(&"c", Vector2i(7, 2)) \
			.secondaries([secure], 2) \
			.with_seed(seed_value))
		assert_eq(_sites_held(state, 1), ["b", "c"], "seed %d: side 1 owns a" % seed_value)
		assert_eq(_sites_held(state, 2), ["a", "b"], "seed %d: side 2 owns c" % seed_value)


# --- Completion ------------------------------------------------------------------------------------------

const _SITE_CELLS := {"b": Vector2i(1, 0), "c": Vector2i(0, 1), "d": Vector2i(1, 1)}


func test_completing_a_secondary_scores_then_completes_then_deals_a_replacement() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 9}) \
		.unit(2, Vector2i(7, 2)).with_stats({StatIds.SPEED: 1}) \
		.site(&"a", Vector2i(0, 0)).site(&"b", _SITE_CELLS["b"]).site(&"c", _SITE_CELLS["c"]) \
		.site(&"d", _SITE_CELLS["d"]) \
		.secondaries([secure], 2))
	var hand := state.objectives.hand(1)
	assert_eq(hand.size(), 2, "setup: two of b, c, d")
	var target := hand[0]
	var kept := hand[1]
	var site := String(target.params["site"])
	var r := _submit(state, MoveOrder.new(1, [_SITE_CELLS[site]]))
	assert_eq(_types(r.events), [UnitMovedEvent.TYPE, &"site_captured", VP, COMPLETED, DEALT])
	var scored := r.events[2] as VictoryPointsScoredEvent
	assert_eq([scored.side, scored.amount, scored.objective_id, scored.mission_id], [1, 15, &"secure_site", target.id])
	var completed := r.events[3] as MissionCompletedEvent
	assert_eq([completed.side, completed.mission_id], [1, target.id])
	assert_eq(completed.cause, &"objectives:missions")
	var dealt := r.events[4] as MissionDealtEvent
	assert_eq(dealt.side, 1)
	assert_eq(int(dealt.mission["id"]), 5, "the next mission id (1–4 were dealt at the start)")
	var remaining := ["b", "c", "d"]
	remaining.erase(site)
	remaining.erase(String(kept.params["site"]))
	assert_eq(dealt.mission["params"], {"site": remaining[0]}, "the one site side 1 neither owns nor holds")
	assert_eq(_hand(state, 1), [[kept.id, "secure_site", kept.params], [5, "secure_site", {"site": remaining[0]}]],
		"the completed mission left the hand; the replacement differs from both")
	assert_eq(state.objectives.side_vp(1), 15)


## Map 8 × 2. Unit 1 (side 1); side 2: unit 2 (trooper), unit 3 (trooper), unit 4 (veteran trooper). Side 1 has
## an Execute commander (id 5, acts first). Pool: hunt_type, hand 2, so side 1 holds both trooper and
## veteran_trooper.
func _hunt_battle() -> BattleState:
	return _engine_for(BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.typed_unit(trooper, 2, Vector2i(7, 0)) \
		.typed_unit(trooper, 2, Vector2i(7, 1)) \
		.typed_unit(veteran_trooper, 2, Vector2i(6, 0)) \
		.commander(1, {CommanderStatIds.SPEED: 10}, [_execute()] as Array[AbilityDef]) \
		.secondaries([hunt_type], 2))


func test_destroying_a_variant_does_not_complete_destroy_its_parent_type() -> void:
	var state := _hunt_battle()
	var trooper_mission := _find(state, 1, &"hunt_type", "unit_type", "trooper")
	var veteran_mission := _find(state, 1, &"hunt_type", "unit_type", "veteran_trooper")
	assert_not_null(trooper_mission, "setup: side 1 hunts troopers")
	assert_not_null(veteran_mission, "setup: side 1 hunts veteran troopers")
	var r := _submit(state, _kill(state, 1, 4))
	var scored := _of_type(r.events, VP)
	assert_eq(scored.size(), 1, "only the exact type's mission")
	assert_eq((scored[0] as VictoryPointsScoredEvent).mission_id, veteran_mission.id)
	var completed := _of_type(r.events, COMPLETED)
	assert_eq(completed.size(), 1)
	assert_eq((completed[0] as MissionCompletedEvent).mission_id, veteran_mission.id)
	assert_eq(_of_type(r.events, DEALT).size(), 0, "no candidate left: trooper is already held")
	assert_eq(_hand(state, 1), [[trooper_mission.id, "hunt_type", {"unit_type": "trooper"}]],
		"the trooper mission stays; the hand stays short")


func test_a_replacement_does_not_complete_on_the_event_that_freed_its_slot() -> void:
	var state := _hunt_battle()
	var trooper_mission := _find(state, 1, &"hunt_type", "unit_type", "trooper")
	var r := _submit(state, _kill(state, 1, 2))
	assert_eq(_of_type(r.events, VP).size(), 1, "one trooper killed, one completion")
	assert_eq(_of_type(r.events, COMPLETED).size(), 1)
	var dealt := _of_type(r.events, DEALT)
	assert_eq(dealt.size(), 1)
	var replacement := (dealt[0] as MissionDealtEvent).mission
	assert_eq(replacement["params"], {"unit_type": "trooper"}, "unit 3 is still a trooper: dealt again")
	assert_ne(int(replacement["id"]), trooper_mission.id, "a new mission")
	assert_eq(state.objectives.hand(1).size(), 2)
	assert_eq(state.objectives.side_vp(1), 20)
	var again := _submit(state, _kill(state, 1, 3))
	assert_eq(_of_type(again.events, VP).size(), 1, "the replacement completes on the next kill")
	assert_eq((_of_type(again.events, COMPLETED)[0] as MissionCompletedEvent).mission_id, int(replacement["id"]))


## Sides 1 and 3 allied against 2. Unit 1 (side 1), unit 2 (side 3), unit 3 (side 2, tank [vehicle]), unit 4
## (side 2, trooper [infantry]), unit 5 (side 2, tank). Side 1's Execute commander (id 6) acts first. Pool:
## hunt_tag [infantry] only, hand 1, so sides 1 and 3 both hold "Destroy an enemy [infantry]".
func test_destroying_a_tagged_stack_completes_destroy_tagged_for_the_killers_side_only() -> void:
	var tag_hunt := DestroyTaggedObjective.create(&"hunt_tag", "Destroy an enemy [{tag}]", 15,
		[&"infantry"] as Array[StringName])
	var state := _engine_for(BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(3, Vector2i(0, 1)) \
		.typed_unit(tank, 2, Vector2i(7, 0)) \
		.typed_unit(trooper, 2, Vector2i(7, 1)) \
		.typed_unit(tank, 2, Vector2i(6, 0)) \
		.commander(1, {CommanderStatIds.SPEED: 10}, [_execute()] as Array[AbilityDef]) \
		.alliance([1, 3]) \
		.secondaries([tag_hunt], 1))
	var mine := _find(state, 1, &"hunt_tag", "tag", "infantry")
	var allys := _find(state, 3, &"hunt_tag", "tag", "infantry")
	assert_not_null(mine, "setup: side 1 hunts [infantry]")
	assert_not_null(allys, "setup: side 3 hunts [infantry]")
	var untagged := _submit(state, _kill(state, 1, 3))
	assert_eq(_of_type(untagged.events, &"unit_died").size(), 1, "setup: the tank dies")
	assert_eq(_of_type(untagged.events, VP).size(), 0, "a stack without the tag completes nothing")
	var r := _submit(state, _kill(state, 1, 4))
	assert_eq(_of_type(r.events, &"unit_died").size(), 1, "setup: the trooper dies")
	var scored := _of_type(r.events, VP)
	assert_eq(scored.size(), 1, "only the killer's side scores")
	var s := scored[0] as VictoryPointsScoredEvent
	assert_eq([s.side, s.amount, s.objective_id, s.mission_id], [1, 15, &"hunt_tag", mine.id])
	var completed := _of_type(r.events, COMPLETED)
	assert_eq(completed.size(), 1)
	assert_eq((completed[0] as MissionCompletedEvent).mission_id, mine.id)
	assert_eq(_of_type(r.events, DEALT).size(), 0, "no hostile [infantry] left to deal")
	assert_eq(state.objectives.hand(1).size(), 0)
	assert_not_null(_find(state, 3, &"hunt_tag", "tag", "infantry"), "the ally's kill doesn't complete side 3's")
	assert_eq(state.objectives.side_vp(3), 0)


# --- Round end: discard and refill -------------------------------------------------------------------------

## Sides 1 and 3 allied against 2. Unit 1 (side 1), unit 2 (side 3), unit 3 (side 2, tank), unit 4 (side 2,
## trooper). Side 3 has an Execute commander (id 5, acts first). Pool: hunt_type, hunt_tag [infantry]; side 1's
## candidates are tank, trooper, [infantry].
func _ally_builder(seed_value: int) -> BattleBuilder:
	var tag_hunt := DestroyTaggedObjective.create(&"hunt_tag", "Destroy an enemy [{tag}]", 15,
		[&"infantry"] as Array[StringName])
	return BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(3, Vector2i(0, 1)) \
		.typed_unit(tank, 2, Vector2i(7, 0)) \
		.typed_unit(trooper, 2, Vector2i(7, 1)) \
		.commander(3, {CommanderStatIds.SPEED: 10}, [_execute()] as Array[AbilityDef]) \
		.alliance([1, 3]) \
		.secondaries([hunt_type, tag_hunt], 2) \
		.with_seed(seed_value)


func test_a_type_whose_last_unit_an_ally_killed_is_discarded_at_round_end_and_replaced() -> void:
	var state: BattleState = null
	var tank_mission: Mission = null
	for seed_value in range(1, 50):
		state = _engine_for(_ally_builder(seed_value))
		tank_mission = _find(state, 1, &"hunt_type", "unit_type", "tank")
		if tank_mission != null:
			break
	assert_not_null(tank_mission, "setup: some seed deals side 1 the tank hunt")
	var kill := _submit(state, _kill(state, 3, 3))
	assert_eq(_of_type(kill.events, &"unit_died").size(), 1, "setup: the ally kills the tank")
	assert_not_null(_find(state, 1, &"hunt_type", "unit_type", "tank"), "an ally's kill doesn't complete it")
	assert_eq(state.objectives.side_vp(1), 0)
	var events := _finish_round(state)
	var discarded := _of_type(events, DISCARDED)
	assert_eq(discarded.size(), 1)
	assert_eq([(discarded[0] as MissionDiscardedEvent).side, (discarded[0] as MissionDiscardedEvent).mission_id],
		[1, tank_mission.id])
	var refills: Array[MissionDealtEvent] = []
	for e in _of_type(events, DEALT):
		if (e as MissionDealtEvent).side == 1:
			refills.append(e as MissionDealtEvent)
	assert_eq(refills.size(), 1, "side 1 is refilled")
	var types := _types(events)
	assert_gt(events.find(discarded[0]), types.find(RoundEndedEvent.TYPE), "after round_ended")
	assert_gt(events.find(refills[0]), events.find(discarded[0]), "discard first, then refill")
	assert_lt(events.find(refills[0]), types.find(RoundStartedEvent.TYPE), "before the next round")
	assert_eq(state.objectives.hand(1).size(), 2)
	assert_null(_find(state, 1, &"hunt_type", "unit_type", "tank"))


# --- Random draws -------------------------------------------------------------------------------------------

func test_a_scenario_without_a_pool_makes_no_random_draws() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 2)) \
		.site(&"a", Vector2i(0, 0)).site(&"b", Vector2i(4, 1)) \
		.primary(1, take))
	assert_eq(state.random.draws, 0)
	_finish_round(state)
	assert_eq(state.random.draws, 0, "no refill rolls either")
	assert_eq(state.objectives.hand(1).size(), 0)
	assert_eq(_of_type(start_events, DEALT).size(), 0)


func test_a_hand_size_of_0_makes_no_random_draws() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 2)) \
		.site(&"a", Vector2i(0, 0)).site(&"b", Vector2i(4, 1)) \
		.secondaries([secure], 0))
	_finish_round(state)
	assert_eq(state.random.draws, 0)
	assert_eq(state.objectives.hand(1).size(), 0)


func test_a_short_hand_stays_short_without_candidates_and_makes_no_roll() -> void:
	var state := _engine_for(BattleBuilder.new().map(["........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(7, 2)) \
		.site(&"a", Vector2i(0, 0)).site(&"b", Vector2i(7, 2)) \
		.secondaries([secure], 2))
	assert_eq(_hand(state, 1), [[1, "secure_site", {"site": "b"}]], "only b is not side 1's")
	assert_eq(_hand(state, 2), [[2, "secure_site", {"site": "a"}]])
	assert_eq(state.random.draws, 2, "one roll per mission dealt, none for the empty slots")
	var events := _finish_round(state)
	assert_eq(_of_type(events, DEALT).size(), 0, "the round-end refill finds nothing")
	assert_eq(state.random.draws, 2, "and rolls nothing")
	assert_eq(state.objectives.hand(1).size(), 1)


# --- Definitions -------------------------------------------------------------------------------------------

func test_describe_fills_the_params() -> void:
	assert_eq(secure.describe({"site": "A"}), "Secure A")
	assert_eq(hunt_type.describe({"unit_type": "trooper"}), "Destroy an enemy trooper")
	assert_eq(hunt_tag.describe({"tag": "infantry"}), "Destroy an enemy [infantry]")


func test_secure_reacts_only_to_its_site_captured_by_its_side() -> void:
	var state := BattleBuilder.new().map(["........"]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(7, 0)) \
		.site(&"a", Vector2i(3, 0)).site(&"b", Vector2i(4, 0)).secondaries([secure], 0).build()
	var ctx := ObjectiveContext.of(state)
	var m := Mission.new()
	m.side = 1
	m.def_id = secure.id
	m.params = {"site": "a"}
	assert_eq(secure.reacts_to(), [&"site_captured"] as Array[StringName])
	assert_eq(secure.on_event(ctx, m, SiteCapturedEvent.new(&"a", 1, 0, 1)), 15)
	assert_eq(secure.on_event(ctx, m, SiteCapturedEvent.new(&"a", 2, 0, 2)), 0, "another side's capture")
	assert_eq(secure.on_event(ctx, m, SiteCapturedEvent.new(&"b", 1, 0, 1)), 0, "another site")


# --- Serialization ---------------------------------------------------------------------------------------

func test_mission_events_round_trip() -> void:
	var codec := BattleEventCodec.create_default()
	var dealt := MissionDealtEvent.new(2, {"id": 7, "def": "hunt_tag", "side": 2, "params": {"tag": "infantry"}})
	var r := codec.decode(JSON.parse_string(JSON.stringify(dealt.to_dict())))
	assert_true(r.is_ok(), str(r.errors))
	var back := r.value as MissionDealtEvent
	assert_eq([back.event_type(), back.side, back.mission], [DEALT, 2,
		{"id": 7, "def": "hunt_tag", "side": 2, "params": {"tag": "infantry"}}])
	assert_true(back.mission["id"] is int, "ids come back as ints")
	var completed := codec.decode(JSON.parse_string(JSON.stringify(MissionCompletedEvent.new(3, 9).to_dict())))
	assert_true(completed.is_ok(), str(completed.errors))
	var c := completed.value as MissionCompletedEvent
	assert_eq([c.event_type(), c.side, c.mission_id], [COMPLETED, 3, 9])
	var discarded := codec.decode(JSON.parse_string(JSON.stringify(MissionDiscardedEvent.new(1, 4).to_dict())))
	assert_true(discarded.is_ok(), str(discarded.errors))
	var d := discarded.value as MissionDiscardedEvent
	assert_eq([d.event_type(), d.side, d.mission_id], [DISCARDED, 1, 4])
