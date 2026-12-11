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
		.unit(2, Vector2i(6, 1)).with_stats({StatIds.SPEED: 5, StatIds.HP: 20, StatIds.DEFENSE: 5}).count(30) \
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
	var state := _initial()
	services.engine.start_battle(state)
	var codec := BattleOrderCodec.create_default()
	for entry: Dictionary in _order_log():
		var decoded := codec.decode(entry)
		assert_true(decoded.is_ok(), str(decoded.errors))
		var r := services.engine.submit(state, decoded.value)
		assert_true(r.is_ok(), "%s: %s" % [entry, r.message])
	return _snapshot(state)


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
		"turns": [t.round_number, t.order.duplicate(), t.index, t.moved, t.action_used, t.ended],
		"over": state.is_over(),
	}


func test_same_seed_and_log_give_the_same_state() -> void:
	var first := _replay()
	var second := _replay()
	assert_eq(first, second)
	assert_eq(first["corpses"], [4], "the small stack died in round 2")
	assert_eq(first["turns"][0], 3, "the log reaches round 3")
	assert_gt(int(first["random"]["draws"]), 0, "crits were rolled")
	assert_false(first["over"])
