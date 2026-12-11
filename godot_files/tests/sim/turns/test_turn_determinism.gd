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
	var t := state.turns
	return {
		"units": units, "corpses": corpses, "random": state.random.to_dict(),
		"turns": [t.round_number, t.order.duplicate(), t.index, t.moved, t.actions_used, t.actions_allowed, t.ended],
		"over": state.is_over(),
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
