extends GutTest
## Travel costs, territory contact and the rules every adventure map must follow (adventure-map.md §4, §7). Each test
## breaks the worked example in one way and expects one message.

var _rules := AdventureRules.load_default()
var _map: AdventureMapDef


func before_each() -> void:
	_map = AdventureMapBuilder.doc_example(_rules)


func _set_tile(cell: Vector2i, terrain: StringName, territory: int) -> void:
	_map.terrain[_map.index(cell)] = _map.terrain_ids.find(terrain)
	_map.territory[_map.index(cell)] = territory


func _assert_problems(expected: Array[String]) -> void:
	assert_eq(AdventureMapValidator.validate(_map, _rules), PackedStringArray(expected))


func test_doc_example_is_valid() -> void:
	_assert_problems([])


func test_crossing_example_is_valid() -> void:
	_map = AdventureMapBuilder.crossing_example(_rules)
	_assert_problems([])


func test_enter_costs() -> void:
	var costs := AdventureTravel.enter_costs(_map, _rules)
	assert_eq(costs[_map.index(Vector2i(1, 1))], 2, "grass")
	assert_eq(costs[_map.index(Vector2i(9, 3))], 1, "road")
	assert_eq(costs[_map.index(Vector2i(0, 0))], TileSearch.BLOCKED, "mountain")
	assert_eq(costs[_map.index(Vector2i(17, 10))], TileSearch.BLOCKED, "inside the city")
	assert_eq(costs[_map.index(Vector2i(17, 13))], 2, "the city's entrance")


func test_guard_zone_blocks_travel_only_when_asked() -> void:
	_map = AdventureMapBuilder.crossing_example(_rules)
	var from := PackedInt32Array([_map.index(Vector2i(2, 4))])
	var target := Vector2i(15, 7)
	assert_true(TileSearch.run(_map.size, AdventureTravel.enter_costs(_map, _rules), from).reached(target))
	var avoiding := AdventureTravel.enter_costs(_map, _rules, _map.guards)
	assert_false(TileSearch.run(_map.size, avoiding, from).reached(target))
	assert_eq(avoiding[_map.index(Vector2i(7, 3))], TileSearch.BLOCKED)
	assert_eq(avoiding[_map.index(Vector2i(6, 3))], 2)


func test_guard_zone_can_be_made_dear_instead() -> void:
	_map = AdventureMapBuilder.crossing_example(_rules)
	var second := AdventureGuard.new()
	second.id = 99
	second.cell = Vector2i(10, 4)
	_map.guards.append(second)
	var costs := AdventureTravel.enter_costs(_map, _rules, _map.guards, 100)
	assert_eq(costs[_map.index(Vector2i(7, 3))], 200, "next to one guard")
	assert_eq(costs[_map.index(Vector2i(9, 4))], 200, "next to both")
	assert_eq(costs[_map.index(Vector2i(6, 3))], 2)
	assert_eq(costs[_map.index(Vector2i(0, 0))], TileSearch.BLOCKED)


func test_touching_pairs() -> void:
	assert_eq(AdventureMapGraph.touching_pairs(_map, _rules), [
		Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 3), Vector2i(2, 3)] as Array[Vector2i])


func test_diagonal_gap_is_an_undeclared_link() -> void:
	_set_tile(Vector2i(11, 6), &"grass", 1)
	_assert_problems(["territories B and C touch at (11, 6) but are not linked"])


func test_declared_link_that_is_walled_off() -> void:
	_map.links.append(TerritoryLink.open(0, 3))
	_assert_problems(["territories A and D are linked but never touch"])


func test_link_kinds_must_match_the_regions() -> void:
	_map.links[0].kind = TerritoryLink.Kind.CROSSING
	_assert_problems(["the link A-B is a crossing inside one region"])
	_map = AdventureMapBuilder.crossing_example(_rules)
	_map.links = [TerritoryLink.open(0, 1)]
	_assert_problems(["the link A-B joins two regions without a crossing"])


func test_crossing_guard_must_exist() -> void:
	_map = AdventureMapBuilder.crossing_example(_rules)
	_map.links[0].guard_id = 9
	_assert_problems(["the link A-B names guard 9, which doesn't exist"])


## A crossing says where its corridor is; the tiles and the guard must agree.
func test_crossing_corridor_is_land_of_its_two_territories() -> void:
	_map = AdventureMapBuilder.crossing_example(_rules)
	_map.links[0].cells.append(Vector2i(0, 0))
	_assert_problems(["the crossing A-B: (0, 0) is not walkable land of A or B"])
	_map.links[0].cells.reverse()
	_assert_problems(["the crossing A-B: (0, 0) is not walkable land of A or B"])
	_map.links[0].cells = []
	_assert_problems(["the crossing A-B has no tiles in A", "the crossing A-B has no tiles in B",
			"the crossing A-B: its centre (8, 4) is not one of its tiles"])
	_map.links[0].cells = [Vector2i(8, 4)]
	_assert_problems(["the crossing A-B has no tiles in B"])


func test_crossing_guard_stands_on_the_centre() -> void:
	_map = AdventureMapBuilder.crossing_example(_rules)
	_map.guards[0].cell = Vector2i(2, 6)
	_assert_problems(["the crossing A-B: guard 3 stands at (2, 6), not on the centre (8, 4)"])


func test_one_guard_per_tile() -> void:
	var second := AdventureGuard.new()
	second.id = 9
	second.cell = _map.guards[0].cell
	second.strength = 1
	_map.guards.append(second)
	_assert_problems(["guards 6 and 9 stand on the same tile (22, 8)"])


func test_region_ids_are_unique() -> void:
	_map = AdventureMapBuilder.crossing_example(_rules)
	_map.regions[1].id = &"west"
	_assert_problems(["region id 'west' is used twice"])


## A small crafted file can hold thousands of guards and objects; checking them must not take minutes.
func test_a_map_full_of_guards_is_checked_quickly() -> void:
	_map = AdventureMapBuilder.crossing_example(_rules)
	for i in 8000:
		var item := AdventureObject.new()
		item.id = 100 + i
		item.def_id = &"pile_gold"
		_map.objects.append(item)
		var guard := AdventureGuard.new()
		guard.id = 10000 + i
		guard.object_id = 8099
		_map.guards.append(guard)
		var link := TerritoryLink.crossing(0, 1, [Vector2i(8, 4)], Vector2i(8, 4))
		link.guard_id = 17999
		_map.links.append(link)
	var start := Time.get_ticks_msec()
	assert_false(AdventureMapValidator.validate(_map, _rules).is_empty())
	assert_lt(Time.get_ticks_msec() - start, 2000)


func test_link_declared_twice() -> void:
	_map.links.append(TerritoryLink.open(1, 0))
	_assert_problems(["the link A-B is declared twice"])


func test_territory_split_in_two() -> void:
	for y in range(1, 6):
		_set_tile(Vector2i(20, y), &"mountain", AdventureMapDef.NO_TERRITORY)
	_set_tile(Vector2i(20, 6), &"mountain", AdventureMapDef.NO_TERRITORY)
	_assert_problems(["territory B is split: (21, 1) can't reach its node"])


func test_two_nodes_in_one_territory() -> void:
	var extra := AdventureObject.new()
	extra.id = 20
	extra.def_id = &"control_node"
	extra.anchor = Vector2i(7, 1)
	extra.territory = 0
	_map.objects.append(extra)
	_assert_problems(["territory A has 2 nodes, expected 1"])


func test_territory_must_name_its_own_node() -> void:
	_map.territories[0].node_id = 5
	_assert_problems(["territory A: object 5 is not its node"])


func test_unknown_content_ids_are_reported() -> void:
	_map.terrain_ids.append(&"lava")
	_map.objects[4].def_id = &"old_mine"
	_map.regions[0].theme = &"moon"
	_map.regions[0].content = &"cheese"
	ArmyFixtures.set_army(_map.guards[0], [[&"nobody", 1]])
	_assert_problems([
		"unknown terrain 'lava'", "region 'r2': unknown theme 'moon'", "region 'r2': unknown content profile 'cheese'",
		"object 5: unknown object 'old_mine'", "guard 6: unknown unit 'nobody'"])


## A file from before the demo units were deleted.
func test_a_map_with_a_deleted_unit_is_refused() -> void:
	ArmyFixtures.set_army(_map.guards[0], [[&"trooper", 10]])
	_map = AdventureMapCodec.decode(AdventureMapCodec.encode(_map)).value
	_assert_problems(["guard 6: unknown unit 'trooper'"])


func test_an_army_has_seven_places() -> void:
	var stacks := []
	for i in 7:
		stacks.append([&"assassin", 1])
	ArmyFixtures.set_army(_map.guards[0], stacks)
	_assert_problems([])
	stacks.append([&"assassin", 1])
	ArmyFixtures.set_army(_map.guards[0], stacks)
	_assert_problems(["guard 6: 8 stacks, at most 7"])


func test_overlapping_and_misplaced_objects() -> void:
	_map.objects[4].anchor = Vector2i(15, 2)
	_map.objects[4].territory = 3
	_assert_problems([
		"object 5 (gold_mine) at (15, 2) stands on territory B, not D"])
	_map.objects[4].territory = 1
	_map.objects[4].anchor = Vector2i(14, 3)
	_assert_problems(["object 5 (gold_mine) at (14, 3) overlaps object 2 at (14, 3)"])
	_map.objects[4].anchor = Vector2i(22, 1)
	_assert_problems(["object 5 (gold_mine) at (22, 1) covers the impassable tile (23, 1)"])


## A map saved while cities were 3x3 tiles: today's city covers what stood beside it.
func test_a_map_with_an_overlapping_city_is_refused() -> void:
	_map.objects[1].def_id = &"city"
	var problems := AdventureMapValidator.validate(_map, _rules)
	assert_has(problems, "object 2 (city) at (13, 3) stands on territory D, not B")
	assert_has(problems, "object 5 (gold_mine) at (16, 2): its visit tile (17, 3) is blocked")


func test_blocked_visit_tile() -> void:
	_map.objects[4].anchor = Vector2i(13, 2)
	_assert_problems(["object 5 (gold_mine) at (13, 2): its visit tile (14, 3) is blocked"])


func test_passable_tiles_belong_to_a_territory() -> void:
	_map.territory[_map.index(Vector2i(1, 1))] = AdventureMapDef.NO_TERRITORY
	_map.territory[_map.index(Vector2i(0, 0))] = 0
	_assert_problems([
		"impassable tile (0, 0) belongs to territory A", "tile (1, 1) belongs to no territory"])


func test_guards_stand_on_free_tiles_and_guard_real_objects() -> void:
	_map.guards[0].cell = Vector2i(16, 2)
	_map.guards[0].object_id = 77
	_assert_problems([
		"guard 6 at (16, 2) stands on a blocked tile", "guard 6 guards object 77, which doesn't exist"])


func test_ids_are_unique() -> void:
	_map.guards[0].id = 5
	_assert_problems(["id 5 is used twice"])


func test_start_slots_are_consecutive() -> void:
	_map.regions[0].start_slot = 2
	_assert_problems(["start positions must be 1, 2, …, found 2"])


func test_map_without_territories_is_an_error() -> void:
	var empty := AdventureMapDef.new()
	assert_eq(AdventureMapValidator.validate(empty, _rules), PackedStringArray(["the map has no territories"]))


func test_a_layer_of_the_wrong_size_is_an_error_not_a_crash() -> void:
	_map.terrain.resize(10)
	_assert_problems(["terrain layer: 10 tiles, expected 384"])


func test_every_territory_can_be_reached() -> void:
	_map = AdventureMapBuilder.crossing_example(_rules)
	for y in range(3, 6):
		_set_tile(Vector2i(9, y), &"mountain", AdventureMapDef.NO_TERRITORY)
	_map.links = []
	_assert_problems(["territory B can't be reached from territory A"])


func test_region_without_territories() -> void:
	var map := AdventureMapBuilder.doc_example(_rules)
	var empty := AdventureRegion.new()
	empty.id = &"nowhere"
	empty.theme = &"grassland"
	empty.content = &"home"
	empty.start_slot = 2
	map.regions.append(empty)
	assert_eq(AdventureMapValidator.validate(map, _rules), PackedStringArray(["region 'nowhere' has no territories"]))
