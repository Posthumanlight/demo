extends GutTest
## A battle with turns is reproducible from its initial state, seed and order log (CLAUDE.md determinism
## rules). The log goes through to_dict() and the order codec, and every order through BattleEngine.
## Round order: 1 (speed 6), 3 (5), 2 (4), 4 (1).

const SEED := 777

var services: BattleServices


func before_each() -> void:
	services = BattleServices.create_default()


func _initial() -> BattleState:
	var shooter := {StatIds.ATTACK: 5, StatIds.ATTACK_RANGE: 8, StatIds.CRIT_CHANCE: 50}
	return BattleBuilder.new().with_seed(SEED).map([".........", ".........", "........."]) \
		.unit(1, Vector2i(0, 0)).with_stats(shooter.merged({StatIds.SPEED: 6})).count(10) \
		.unit(1, Vector2i(0, 2)).with_stats(shooter.merged({StatIds.SPEED: 4})).count(10) \
		.unit(2, Vector2i(6, 1)).with_stats({StatIds.SPEED: 5, StatIds.HP: 20, StatIds.DEFENCE: 5}).count(30) \
		.unit(2, Vector2i(8, 0)).with_stats({StatIds.SPEED: 1, StatIds.HP: 5}).count(2).build()


func _order_log() -> Array:
	# Untyped on purpose (CLAUDE.md leak traps).
	var orders := [
		AttackOrder.new(1, 3), EndTurnOrder.new(3), AttackOrder.new(2, 3), EndTurnOrder.new(4),  # round 1
		MoveOrder.new(1, [Vector2i(1, 0)]), AttackOrder.new(1, 4), EndTurnOrder.new(3), AttackOrder.new(2, 3),  # round 2
		EndTurnOrder.new(1),  # round 3
	]
	var entries := []
	for order: BattleOrder in orders:
		entries.append(JSON.parse_string(JSON.stringify(order.to_dict())))
	return entries


func _replay() -> Dictionary:
	return _replay_log(_initial(), _order_log())


func _replay_log(state: BattleState, log_entries: Array) -> Dictionary:
	var events := []
	for e in services.engine.start_battle(state):
		events.append(e.to_dict())
	var codec := BattleOrderCodec.create_default()
	for entry: Dictionary in log_entries:
		var decoded := codec.decode(entry)
		assert_true(decoded.is_ok(), str(decoded.errors))
		var r := services.engine.submit(state, decoded.value)
		assert_true(r.is_ok(), "%s: %s" % [entry, r.message])
		for e in r.events:
			events.append(e.to_dict())
	var snapshot := _snapshot(state)
	snapshot["events"] = events
	return snapshot


func _snapshot(state: BattleState) -> Dictionary:
	var units := {}
	for unit in state.sorted_units():
		units[unit.id] = [unit.anchor, unit.health.count, unit.health.top_hp]
	var corpses := []
	for corpse in state.sorted_corpses():
		corpses.append(corpse.id)
	# Every actor's pools (unit energy, commander TP) and running cooldowns, by id; the cooldowns sorted.
	var actors := {}
	for actor in state.sorted_actors():
		var pools := []
		for pool in actor.pools.all():
			pools.append([String(pool.def.id), pool.current])
		var cooldowns := []
		for id in actor.abilities_state.cooling_ids():
			cooldowns.append([String(id), actor.abilities_state.cooldown(id)])
		actors[actor.id] = {"pools": pools, "cooldowns": cooldowns}
	var side_tp := {}
	for side: int in [1, 2]:
		var tp := state.side_pool(side, CommanderStatIds.TACTICS_POINTS)
		side_tp[side] = tp.current if tp != null else -1
	var t := state.turns
	return {
		"units": units, "corpses": corpses, "random": state.random.to_dict(),
		"turns": [t.round_number, t.order.duplicate(), t.index, t.moved, t.actions_used, t.actions_allowed, t.ended,
			t.extra_turns_granted()],
		"over": state.is_over(),
		"actors": actors, "side_tp": side_tp,
	}


func test_same_seed_and_log_give_the_same_state() -> void:
	var first := _replay()
	var second := _replay()
	assert_eq(first, second, "identical events and state")
	assert_gt(first["events"].size(), 10, "the events were recorded")
	assert_eq(first["corpses"], [4], "the small stack died in round 2")
	assert_eq(first["turns"][0], 3, "the log reaches round 3")
	assert_gt(int(first["random"]["draws"]), 0, "crits were rolled")
	assert_false(first["over"])


## The same battle with a commander per side (ids 5 and 6: after the units, by side). Round order:
## 5 (speed 7), 1 (6), 3 (5), 2 (4), 6 (3), 4 (1); each commander only ends its turn.
func _initial_with_commanders() -> BattleState:
	var shooter := {StatIds.ATTACK: 5, StatIds.ATTACK_RANGE: 8, StatIds.CRIT_CHANCE: 50}
	return BattleBuilder.new().with_seed(SEED).map([".........", ".........", "........."]) \
		.unit(1, Vector2i(0, 0)).with_stats(shooter.merged({StatIds.SPEED: 6})).count(10) \
		.unit(1, Vector2i(0, 2)).with_stats(shooter.merged({StatIds.SPEED: 4})).count(10) \
		.unit(2, Vector2i(6, 1)).with_stats({StatIds.SPEED: 5, StatIds.HP: 20, StatIds.DEFENCE: 5}).count(30) \
		.unit(2, Vector2i(8, 0)).with_stats({StatIds.SPEED: 1, StatIds.HP: 5}).count(2) \
		.commander(1, {CommanderStatIds.SPEED: 7}).commander(2, {CommanderStatIds.SPEED: 3}).build()


func _order_log_with_commanders() -> Array:
	# Untyped on purpose (CLAUDE.md leak traps).
	var orders := [
		EndTurnOrder.new(5), AttackOrder.new(1, 3), EndTurnOrder.new(3), AttackOrder.new(2, 3),  # round 1
		EndTurnOrder.new(6), EndTurnOrder.new(4),
		EndTurnOrder.new(5), MoveOrder.new(1, [Vector2i(1, 0)]), AttackOrder.new(1, 4), EndTurnOrder.new(3),  # round 2
		AttackOrder.new(2, 3), EndTurnOrder.new(6),
		EndTurnOrder.new(5), EndTurnOrder.new(1),  # round 3
	]
	var entries := []
	for order: BattleOrder in orders:
		entries.append(JSON.parse_string(JSON.stringify(order.to_dict())))
	return entries


func _replay_with_commanders() -> Dictionary:
	var state := _initial_with_commanders()
	var snapshot := _replay_log(state, _order_log_with_commanders())
	var commanders := {}
	for side: int in [1, 2]:
		var c := state.commander_of(side)
		commanders[side] = [c.id, c.tactics_points().current]
	snapshot["commanders"] = commanders
	return snapshot


func test_same_seed_and_log_give_the_same_state_with_commanders() -> void:
	var first := _replay_with_commanders()
	var second := _replay_with_commanders()
	assert_eq(first, second, "identical events and state")
	assert_gt(first["events"].size(), 10, "the events were recorded")
	assert_eq(first["commanders"][1][0], 5, "commander ids come after the units, by side")
	assert_eq(first["commanders"][2][0], 6)
	assert_eq(first["turns"][1], [5, 1, 3, 2, 6], "both commanders are in round 3's order (unit 4 died)")
	assert_eq(first["corpses"], [4], "the small stack died in round 2")
	assert_eq(first["turns"][0], 3, "the log reaches round 3")
	assert_eq(first["turns"][2], 2, "unit 3 is active after both side 1 actors ended their turns")
	assert_gt(int(first["random"]["draws"]), 0, "crits were rolled")
	assert_false(first["over"])


## Every shipped active ability in one battle (Review Focus 5). Round order: commander 5 (speed 20), unit 2
## (side 2, speed 8), unit 1 (gunship, speed 6), unit 3 (side 2, speed 1), commander 6 (speed 0 -> last).
## Unit 4 (side 1) starts wounded (2 of 4 left, top 5 HP), so Resurrect has a damaged stack to aim at.
func _initial_with_abilities() -> BattleState:
	var gunship_abilities: Array[AbilityDef] = [load("res://data/abilities/line_shot.tres")]
	var cmd_abilities: Array[AbilityDef] = []
	for id: String in ["rally", "strike", "bombard", "resurrect"]:
		cmd_abilities.append(load("res://data/abilities/%s.tres" % id))
	var tough := {StatIds.HP: 30, StatIds.DEFENCE: 1, StatIds.CRIT_CHANCE: 50}
	var state := BattleBuilder.new().with_seed(SEED).map([".........", ".........", "........."]) \
		.unit(1, Vector2i(0, 1)).with_stats({StatIds.ATTACK: 10, StatIds.SPEED: 6, StatIds.CRIT_CHANCE: 50, StatIds.MAX_ENERGY: 20, StatIds.ENERGY_REGEN: 5}) \
			.with_ability(gunship_abilities[0]).count(10) \
		.unit(2, Vector2i(4, 1)).with_stats(tough.merged({StatIds.SPEED: 8})).count(6) \
		.unit(2, Vector2i(5, 1)).with_stats(tough.merged({StatIds.SPEED: 1})).count(6) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 2, StatIds.HP: 10}).count(4) \
		.commander(1, {CommanderStatIds.SPEED: 20, CommanderStatIds.MAGIC: 3, CommanderStatIds.MAX_TACTICS_POINTS: 60, CommanderStatIds.ACTIONS_PER_TURN: 4}, cmd_abilities) \
		.commander(2, {CommanderStatIds.SPEED: 0}).build()
	state.unit(4).health.take_damage(25, 10)
	return state


## The commander's four orders. Untyped on purpose (CLAUDE.md leak traps).
func _ability_log(state: BattleState) -> Array:
	var c := state.commander_of(1).id
	return [
		UseAbilityOrder.new(c, &"strike", AbilityTarget.unit(2)),
		UseAbilityOrder.new(c, &"bombard", AbilityTarget.at_cell(Vector2i(4, 1))),
		UseAbilityOrder.new(c, &"rally", AbilityTarget.unit(1)),
		UseAbilityOrder.new(c, &"resurrect", AbilityTarget.unit(4)),
	]


## Submits `order` as a log entry would arrive: to_dict, JSON and back through the order codec. Records the
## events (as dicts) and which abilities were used.
func _submit_logged(state: BattleState, order: BattleOrder, events: Array, used: Dictionary) -> void:
	var entry: Dictionary = JSON.parse_string(JSON.stringify(order.to_dict()))
	var decoded := BattleOrderCodec.create_default().decode(entry)
	assert_true(decoded.is_ok(), str(decoded.errors))
	if not decoded.is_ok():
		return
	var r := services.engine.submit(state, decoded.value)
	assert_true(r.is_ok(), "%s: %s" % [entry, r.message])
	for e in r.events:
		events.append(e.to_dict())
		if e is AbilityUsedEvent:
			used[String((e as AbilityUsedEvent).ability_id)] = true


func _replay_abilities() -> Dictionary:
	var state := _initial_with_abilities()
	var events := []
	for e in services.engine.start_battle(state):
		events.append(e.to_dict())
	var used := {}
	# The commander's four orders; Resurrect ends its turn.
	for order: BattleOrder in _ability_log(state):
		_submit_logged(state, order, events, used)
	_submit_logged(state, EndTurnOrder.new(state.turns.active_id()), events, used)
	# The rallied gunship (extra turn) or the next actor fires Line Shot when it is the gunship's turn.
	var guard := 0
	while state.turns.active_id() != 1 and guard < 10 and not state.is_over():
		_submit_logged(state, EndTurnOrder.new(state.turns.active_id()), events, used)
		guard += 1
	_submit_logged(state, UseAbilityOrder.new(1, &"line_shot", AbilityTarget.at_cell(Vector2i(8, 1))), events, used)
	var snapshot := _snapshot(state)
	snapshot["events"] = events
	snapshot["used"] = used.keys()
	return snapshot


func test_same_seed_and_log_give_the_same_state_with_every_ability() -> void:
	var first := _replay_abilities()
	var second := _replay_abilities()
	assert_eq(first, second, "identical events and state")
	var used: Array = first["used"].duplicate()
	used.sort()
	assert_eq(used, ["bombard", "line_shot", "rally", "resurrect", "strike"], "all five abilities ran")
	assert_gt(int(first["random"]["draws"]), 0, "crits were rolled")
	assert_eq(first["units"][4][1], 4, "Resurrect brought the wounded stack back to 4 creatures")
	assert_eq(first["actors"][1]["cooldowns"], [["line_shot", 3]], "the snapshot holds the gunship's cooldown")
	assert_eq(first["side_tp"][1], 60 - 5 - 8 - 8 - 10, "and side 1's TP after the four skills")


## Objective play (Review Focus 4): sites, primaries, secondary hands, VP and site owners replay identically.
## Unit 1 (side 1, speed 6) steps onto site S, then kills the weak foe stack 2. Both foe stacks share one type,
## and the pool is only "destroy an enemy <type>" with hand size 1, so side 1's hand is that mission for the foe
## type: the kill completes it and a replacement is dealt (the other foe stack is still alive).
func _initial_with_objectives() -> BattleState:
	var shooter := {StatIds.ATTACK: 5, StatIds.ATTACK_RANGE: 8, StatIds.CRIT_CHANCE: 50, StatIds.SPEED: 6}
	var foe := UnitDef.create(&"foe", {StatIds.SIZE: 1, StatIds.MOVEMENT: 5, StatIds.SPEED: 1, StatIds.HP: 5},
		[] as Array[StringName], UnitDef.MODE_GROUND)
	var pool := [load("res://data/objectives/hunt_type.tres")]
	return BattleBuilder.new().with_seed(SEED).map([".........", ".........", "........."]) \
		.unit(1, Vector2i(0, 0)).with_stats(shooter).count(10) \
		.typed_unit(foe, 2, Vector2i(4, 0)).count(2) \
		.typed_unit(foe, 2, Vector2i(8, 2)).count(30) \
		.site(&"S", Vector2i(1, 0), "Site S").site(&"T", Vector2i(7, 2), "Site T") \
		.primary(1, load("res://data/objectives/destroy_enemy.tres")) \
		.primary(2, load("res://data/objectives/take_sites.tres")) \
		.secondaries(pool, 1).vp_cap(60).round_limit(8).build()


func _hands_of(state: BattleState) -> Dictionary:
	var hands := {}
	for side: int in [1, 2]:
		var hand := []
		for m in state.objectives.hand(side):
			hand.append(m.to_dict())
		hands[side] = hand
	return hands


func _replay_objectives() -> Dictionary:
	var state := _initial_with_objectives()
	var events := []
	for e in services.engine.start_battle(state):
		events.append(e.to_dict())
	var initial_hands := _hands_of(state)
	var orders := [MoveOrder.new(1, [Vector2i(1, 0)]), AttackOrder.new(1, 2)]
	var codec := BattleOrderCodec.create_default()
	var guard := 0
	while not state.is_over() and state.turns.round_number < 3 and guard < 30:
		var order: BattleOrder
		if not orders.is_empty():
			order = orders.pop_front()
		else:
			order = EndTurnOrder.new(state.turns.active_id())
		var entry: Dictionary = JSON.parse_string(JSON.stringify(order.to_dict()))
		var decoded := codec.decode(entry)
		assert_true(decoded.is_ok(), str(decoded.errors))
		var r := services.engine.submit(state, decoded.value)
		assert_true(r.is_ok(), "%s: %s" % [entry, r.message])
		for e in r.events:
			events.append(e.to_dict())
		guard += 1
	var snapshot := _snapshot(state)
	snapshot["events"] = events
	var obj := state.objectives
	var vp := {}
	var owners := {}
	for side: int in [1, 2]:
		vp[side] = obj.side_vp(side)
	for s in obj.sorted_sites():
		owners[String(s.id)] = s.owner_side
	snapshot["vp"] = vp
	snapshot["hands"] = _hands_of(state)
	snapshot["initial_hands"] = initial_hands
	snapshot["owners"] = owners
	snapshot["outcome"] = [] if state.outcome == null else [Array(state.outcome.winner_sides), state.outcome.reason]
	return snapshot


func test_same_seed_and_log_give_the_same_objective_state() -> void:
	var first := _replay_objectives()
	var second := _replay_objectives()
	assert_eq(first, second, "identical events, VP, hands, site owners and outcome")
	assert_eq(first["owners"]["S"], 1, "unit 1 captured the site it moved onto")
	assert_eq(first["corpses"], [2], "the weak stack died")
	assert_gt(first["vp"][1], 0, "side 1 scored")
	assert_gt(first["turns"][0], 1, "a round ended")
	assert_gt(int(first["random"]["draws"]), 0)
	var types := []
	for e: Dictionary in first["events"]:
		types.append(e["type"])
	var completed := types.find("mission_completed")
	assert_gt(completed, -1, "the secondary was completed")
	assert_gt(types.find("mission_dealt", completed + 1), completed, "and a replacement was dealt after it")
	assert_eq(first["initial_hands"][1].size(), 1)
	assert_eq(first["hands"][1].size(), 1, "side 1's hand is refilled")
	assert_ne(first["hands"][1][0]["id"], first["initial_hands"][1][0]["id"], "with a new mission")
