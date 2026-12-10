extends GutTest
## A battle is reproducible from its initial state, seed and order log (CLAUDE.md determinism rules).
## The log goes through to_dict() and the order codec, as it would when stored or sent.

const SEED := 4242

var services: BattleServices


func before_each() -> void:
	services = BattleServices.create_default()


func _initial(random_seed: int) -> BattleState:
	var shooter := {StatIds.ATTACK: 5, StatIds.ATTACK_RANGE: 8, StatIds.CRIT_CHANCE: 50}
	return BattleBuilder.new().with_seed(random_seed).map([".........", ".........", "........."]) \
		.unit(1, Vector2i(0, 0)).with_stats(shooter).count(10) \
		.unit(1, Vector2i(0, 2)).with_stats(shooter).count(10) \
		.unit(2, Vector2i(6, 1)).with_stats({StatIds.HP: 20, StatIds.DEFENSE: 5}).count(30) \
		.unit(2, Vector2i(8, 0)).with_stats({StatIds.HP: 5}).count(2).build()


func _order_log() -> Array:
	# Untyped on purpose: a typed Array[BattleOrder] here made Godot report leaks at exit.
	var orders := [
		AttackOrder.new(1, 3), AttackOrder.new(2, 3), MoveOrder.new(1, [Vector2i(1, 0)]),
		AttackOrder.new(1, 4), AttackOrder.new(2, 3), AttackOrder.new(1, 3), AttackOrder.new(2, 3),
	]
	var entries := []
	for order: BattleOrder in orders:
		entries.append(JSON.parse_string(JSON.stringify(order.to_dict())))
	return entries


func _replay(random_seed: int) -> Dictionary:
	var state := _initial(random_seed)
	var codec := BattleOrderCodec.create_default()
	for entry: Dictionary in _order_log():
		var decoded := codec.decode(entry)
		assert_true(decoded.is_ok(), str(decoded.errors))
		var r := services.processor.process(state, decoded.value)
		assert_true(r.is_ok(), r.message)
	return _snapshot(state)


func _snapshot(state: BattleState) -> Dictionary:
	var units := {}
	for unit in state.sorted_units():
		units[unit.id] = [unit.anchor, unit.health.count, unit.health.top_hp]
	var corpses := []
	for corpse in state.sorted_corpses():
		corpses.append(corpse.id)
	return {"units": units, "corpses": corpses, "random": state.random.to_dict()}


func test_same_seed_and_log_give_the_same_state() -> void:
	var first := _replay(SEED)
	var second := _replay(SEED)
	assert_eq(first, second)
	assert_gt(int(first["random"]["draws"]), 0, "crits were rolled")
	assert_eq(first["corpses"], [4], "the small stack died")
