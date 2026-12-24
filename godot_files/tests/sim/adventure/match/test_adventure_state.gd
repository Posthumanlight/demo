extends GutTest
## What is true on the map during a match (docs/strategic design/heroes.md §4, map-turns-and-orders.md §9).

var _rules := AdventureRules.load_default()


func _json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))


func test_fixture_is_a_valid_map() -> void:
	assert_eq(AdventureMapValidator.validate(MatchFixtures.three_homes(_rules), _rules), PackedStringArray())


func test_new_match() -> void:
	var state := MatchFixtures.state(_rules)
	assert_eq(state.day, 1)
	assert_eq(state.player_ids(), PackedInt32Array([1, 2, 3]))
	var heroes := state.sorted_heroes()
	assert_eq(heroes.map(func(hero: AdventureHero) -> Array: return [hero.id, hero.player, hero.def.id, hero.cell, hero.moves]), [
		[1, 1, &"aurelia", Vector2i(2, 4), 60],
		[2, 2, &"cassian", Vector2i(20, 7), 60],
		[3, 3, &"theodora", Vector2i(28, 4), 60],
	])
	for id in state.player_ids():
		for resource in _rules.match_start.resources:
			assert_eq(state.player(id).amount(resource), _rules.match_start.resources[resource])
	assert_eq([state.owner_of(3), state.owner_of(1), state.owner_of(MatchFixtures.MINE)], [2, 1, 0],
			"where a player starts belongs to that player")


func test_no_start_positions_is_an_error() -> void:
	var map := MatchFixtures.three_homes(_rules)
	for region in map.regions:
		region.start_slot = 0
	assert_eq(AdventureMatchFactory.new_state(map, _rules).errors, PackedStringArray(["the map has no start positions"]))


func test_finding_heroes() -> void:
	var state := MatchFixtures.state(_rules)
	var second := state.add_hero(1, _rules.hero(&"cassian"), Vector2i(5, 5))
	assert_eq(second.id, 4)
	assert_eq(state.heroes_of(1).map(func(hero: AdventureHero) -> int: return hero.id), [1, 4])
	assert_eq(state.hero_at(Vector2i(5, 5)), second)
	assert_null(state.hero_at(Vector2i(5, 6)))
	assert_null(state.hero(9))


func test_things_change_once() -> void:
	var state := MatchFixtures.state(_rules)
	assert_eq(state.living_guards().size(), 1)
	assert_false(state.is_taken(MatchFixtures.PILE_A))
	state.take(MatchFixtures.PILE_A)
	state.beat(MatchFixtures.GUARD)
	state.set_owner(MatchFixtures.MINE, 3)
	assert_true(state.is_taken(MatchFixtures.PILE_A))
	assert_true(state.is_beaten(MatchFixtures.GUARD))
	assert_eq(state.living_guards(), [] as Array[AdventureGuard])
	assert_eq(state.owned_objects(), PackedInt32Array([1, 3, 4, 7]))


func test_copy_is_independent() -> void:
	var state := MatchFixtures.state(_rules)
	var before := state.to_dict()
	var copy := state.copy()
	assert_eq(copy.to_dict(), before)
	copy.day = 5
	copy.player(1).gain(&"gold", 7)
	copy.hero(1).cell = Vector2i(3, 4)
	copy.hero(1).moves = 0
	copy.add_hero(2, _rules.hero(&"leontius"), Vector2i(4, 4))
	copy.set_owner(MatchFixtures.MINE, 1)
	copy.take(MatchFixtures.PILE_A)
	copy.beat(MatchFixtures.GUARD)
	for key: String in before:
		if key != "v":
			assert_ne(copy.to_dict()[key], before[key], "'%s' was changed in the copy" % key)
	assert_eq(state.to_dict(), before)
	assert_eq(copy.map, state.map, "the map is shared")


func test_state_survives_json() -> void:
	var state := MatchFixtures.state(_rules)
	state.player(2).gain(&"gold", 123456)
	state.set_owner(MatchFixtures.MINE, 1)
	state.take(MatchFixtures.PILE_A)
	state.beat(MatchFixtures.GUARD)
	var read := AdventureState.from_dict(_json(state.to_dict()), state.index)
	assert_true(read.is_ok(), str(read.errors))
	assert_eq((read.value as AdventureState).to_dict(), state.to_dict())


func test_broken_state_is_reported() -> void:
	var state := MatchFixtures.state(_rules)
	var data := _json(state.to_dict())
	data["heroes"][0]["def"] = "ghost"
	data["heroes"][1]["player"] = 8
	data["owners"] = [{"object": 99, "player": 1}]
	data["taken"] = [MatchFixtures.GUARD]
	assert_eq(AdventureState.from_dict(data, state.index).errors, PackedStringArray([
		"heroes[0].def: unknown hero 'ghost'",
		"heroes[1].player: no player 8",
		"owners[0].object: no object 99",
		"taken: no object 11",
	]))
	data = _json(state.to_dict())
	data["v"] = 99
	assert_eq(AdventureState.from_dict(data, state.index).errors, PackedStringArray([
		"match state version 99 is not supported (expected 1)"]))


func test_index_finds_visit_tiles_and_guards() -> void:
	var index := MatchFixtures.state(_rules).index
	assert_eq(index.visited_at(MatchFixtures.MINE_ENTRANCE), PackedInt32Array([MatchFixtures.MINE]))
	assert_eq(index.visited_at(Vector2i(5, 4)), PackedInt32Array([MatchFixtures.PILE_A]))
	assert_eq(index.visited_at(Vector2i(10, 6)), PackedInt32Array(), "the mine itself is no visit tile")
	assert_eq(index.guards_near(Vector2i(12, 2)), PackedInt32Array([MatchFixtures.GUARD]))
	assert_eq(index.guards_near(Vector2i(13, 1)), PackedInt32Array([MatchFixtures.GUARD]))
	assert_eq(index.guards_near(Vector2i(12, 3)), PackedInt32Array())
	assert_eq(index.object(MatchFixtures.MINE).def_id, &"gold_mine")
	assert_eq(index.object_def(MatchFixtures.MINE).display_name, "Gold mine")
	assert_eq([index.object(MatchFixtures.GUARD), index.guard(MatchFixtures.MINE)], [null, null])


func test_step_costs() -> void:
	var index := MatchFixtures.state(_rules).index
	assert_eq(index.step_cost(Vector2i(2, 4), Vector2i(3, 4)), 4, "grass")
	assert_eq(index.step_cost(Vector2i(2, 4), Vector2i(3, 5)), 6, "diagonal")
	assert_eq(index.step_cost(Vector2i(6, 6), Vector2i(7, 6)), TileSearch.BLOCKED, "a mountain")
	assert_eq(index.step_cost(Vector2i(2, 4), Vector2i(2, 3)), TileSearch.BLOCKED, "a building")
	assert_eq(index.step_cost(Vector2i(0, 0), Vector2i(-1, 0)), TileSearch.BLOCKED, "off the map")
