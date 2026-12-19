extends GutTest
## TurnFeedModel (docs/design/combat-ui.md §5): the turn feed's entries are the actors still to act this round,
## active first, as plain data for the icons.

const DEMO := preload("res://data/scenarios/demo_sandbox.tres")

var services: BattleServices


func before_each() -> void:
	services = BattleServices.create_default()


## Side 1: unit 1 (speed 5, 4 creatures), unit 2 (speed 3). Side 2: unit 3 (speed 1). Order: 1, 2, 3.
func _battle(started := true) -> BattleState:
	var state := BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 5}).count(4) \
		.unit(1, Vector2i(0, 1)).with_stats({StatIds.SPEED: 3}) \
		.unit(2, Vector2i(7, 0)).with_stats({StatIds.SPEED: 1}) \
		.build()
	if started:
		services.engine.start_battle(state)
	return state


func _demo() -> BattleState:
	var result := BattleFactory.from_scenario(DEMO, RulesData.load_default(), 1)
	assert_true(result.is_ok(), "demo scenario builds")
	var state: BattleState = result.value
	services.engine.start_battle(state)
	return state


func _ids(entries: Array[TurnFeedEntry]) -> Array[int]:
	var out: Array[int] = []
	for entry in entries:
		out.append(entry.actor_id)
	return out


## Destroys a stack through the damage pipeline (test setup, outside the turn flow).
func _kill(state: BattleState, id: int) -> void:
	var request := DamageRequest.new(null, state.unit(id))
	request.flat_amount = 1_000_000
	request.ignores_defence = true
	services.damage.deal(state, request)
	assert_not_null(state.corpse(id), "setup: unit %d is a corpse" % id)


func test_entries_follow_remaining_active_first() -> void:
	var state := _demo()
	var entries := TurnFeedModel.entries(state)
	assert_false(entries.is_empty())
	assert_eq(_ids(entries), state.turns.remaining())
	assert_true(entries[0].is_active, "the first entry is the active actor")
	assert_eq(entries[0].actor_id, state.turns.active_id())
	for i in range(1, entries.size()):
		assert_false(entries[i].is_active, "only the first entry is active")


func test_unit_entry_fields() -> void:
	var state := _battle()
	var entry := TurnFeedModel.entries(state)[0]
	var unit := state.unit(1)
	assert_eq(entry.actor_id, 1)
	assert_eq(entry.side, 1)
	assert_eq(entry.count, 4)
	assert_false(entry.is_commander)
	assert_eq(entry.label, SandboxHud.describe_actor(unit))
	assert_eq(entry.initials, TurnFeedModel.initials_of(unit.display_name()))


func test_dead_actor_is_skipped() -> void:
	var state := _battle()
	_kill(state, 2)
	assert_eq(_ids(TurnFeedModel.entries(state)), [1, 3] as Array[int])


func test_extra_turn_appears_twice() -> void:
	var state := _battle()
	state.turns.grant_extra_turn(state.turns.active_id())
	var ids := _ids(TurnFeedModel.entries(state))
	assert_eq(ids, [1, 1, 2, 3] as Array[int])
	var entries := TurnFeedModel.entries(state)
	assert_true(entries[0].is_active)
	assert_false(entries[1].is_active, "the extra turn is still to come")


func test_commander_entry() -> void:
	var state := _demo()
	var found: TurnFeedEntry = null
	for entry in TurnFeedModel.entries(state):
		if entry.is_commander:
			found = entry
			break
	assert_not_null(found, "the demo's commanders are in the round")
	if found == null:
		return
	var commander := state.actor(found.actor_id)
	assert_true(commander.is_commander())
	assert_eq(found.count, 0)
	assert_eq(found.side, commander.side)
	assert_true(found.label.begins_with("[Cmd] "), found.label)
	assert_eq(found.label, SandboxHud.describe_actor(commander))


func test_empty_before_start_and_after_end() -> void:
	var state := _battle(false)
	assert_eq(TurnFeedModel.entries(state).size(), 0, "before the battle starts")
	services.engine.start_battle(state)
	assert_eq(TurnFeedModel.entries(state).size(), 3)
	_kill(state, 3)
	services.engine.submit(state, EndTurnOrder.new(state.turns.active_id()))
	assert_true(state.is_over(), "setup: side 2 is wiped out")
	assert_eq(TurnFeedModel.entries(state).size(), 0, "after the battle ends")


func test_initials() -> void:
	assert_eq(TurnFeedModel.initials_of("Magi Noviate"), "MN")
	assert_eq(TurnFeedModel.initials_of("Trooper"), "TR")
	assert_eq(TurnFeedModel.initials_of("field commander of the line"), "FC", "first two words only")
	assert_eq(TurnFeedModel.initials_of("  Heavy   gunner "), "HG", "extra spaces")
	assert_eq(TurnFeedModel.initials_of("X"), "X", "a one-letter name")
	assert_eq(TurnFeedModel.initials_of(""), "?")
