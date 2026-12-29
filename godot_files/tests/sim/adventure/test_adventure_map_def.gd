extends GutTest
## The adventure map model: lookups, the versioned dictionary and the ASCII picture (adventure-map.md §7-§8).

var _rules := AdventureRules.load_default()


## The dictionary as it comes back from a file: through JSON text, where every number is a float.
func _through_json(map: AdventureMapDef) -> Dictionary:
	return JSON.parse_string(JSON.stringify(map.to_dict()))


func _error_of(data: Dictionary) -> String:
	var result := AdventureMapDef.from_dict(data)
	assert_false(result.is_ok())
	return "" if result.errors.is_empty() else result.errors[0]


func test_doc_example_lookups() -> void:
	var map := AdventureMapBuilder.doc_example(_rules)
	assert_eq(map.size, Vector2i(24, 16))
	assert_eq(map.territory_at(Vector2i(13, 3)), 1)
	assert_eq(map.territory_at(Vector2i(0, 0)), AdventureMapDef.NO_TERRITORY)
	assert_eq(map.territory_at(Vector2i(-1, 3)), AdventureMapDef.NO_TERRITORY)
	assert_eq(map.terrain_id_at(Vector2i(9, 3)), &"road")
	assert_eq(map.terrain_id_at(Vector2i(0, 0)), &"mountain")
	var node := map.node_of(3)
	assert_eq(node.def_id, &"city")
	assert_eq(_rules.object_def(node.def_id).entrance_cell(node.anchor), Vector2i(17, 13))
	assert_eq(map.object(node.id), node)
	assert_null(map.object(99))


func test_object_and_guard_lookup_by_tile() -> void:
	var map := AdventureMapBuilder.doc_example(_rules)
	assert_eq(map.object_at(Vector2i(17, 2), _rules).def_id, &"gold_mine")
	assert_eq(map.object_at(Vector2i(19, 12), _rules).def_id, &"city")
	assert_null(map.object_at(Vector2i(17, 3), _rules), "the visit tile is not the object")
	assert_eq(map.guard_at(Vector2i(22, 8)).strength, 100)
	assert_null(map.guard_at(Vector2i(21, 8)))


func test_links_are_stored_with_the_lower_territory_first() -> void:
	var link := TerritoryLink.open(3, 1)
	assert_eq([link.a, link.b, link.is_crossing()], [1, 3, false])
	assert_eq(link.other(1), 3)
	assert_eq(link.other(3), 1)


func test_dict_round_trip_through_json() -> void:
	for map: AdventureMapDef in [AdventureMapBuilder.doc_example(_rules), AdventureMapBuilder.crossing_example(_rules)]:
		map.template_id = &"border_duel"
		map.seed = -7
		map.generator_version = 1
		map.attempt = 3
		var stack := GuardStack.new()
		stack.unit_id = &"magi_noviate"
		stack.count = 12
		map.guards[0].stacks = [stack]
		var result := AdventureMapDef.from_dict(_through_json(map))
		assert_eq(result.errors, PackedStringArray())
		assert_eq(result.value.to_dict(), map.to_dict())
		assert_eq(result.value.guards[0].stacks[0].unit_id, &"magi_noviate")
		assert_eq(result.value.links[0].cells, map.links[0].cells)
		assert_eq(result.value.seed, -7)


func test_from_dict_rejects_other_versions_and_layer_sizes() -> void:
	var data := _through_json(AdventureMapBuilder.doc_example(_rules))
	data["v"] = 2
	assert_eq(_error_of(data), "map version 2 is not supported (expected 1)")
	data["v"] = 1
	data["size"] = [24, 15]
	assert_eq(_error_of(data), "terrain: expected 360 tiles")
	data["size"] = [24, 500]
	assert_eq(_error_of(data), "size: expected 2 integers from 1 to 192")


func test_from_dict_rejects_data_that_would_index_out_of_range() -> void:
	var map := AdventureMapBuilder.doc_example(_rules)
	map.terrain[5] = 9
	assert_eq(_error_of(_through_json(map)), "terrain: tile (5, 0) has the unknown value 9")
	map = AdventureMapBuilder.doc_example(_rules)
	map.territory[25] = 4
	assert_eq(_error_of(_through_json(map)), "territory: tile (1, 1) has the unknown value 4")
	map = AdventureMapBuilder.doc_example(_rules)
	map.territories[2].region = 1
	assert_eq(_error_of(_through_json(map)), "territories[2].region: expected an integer from 0 to 0")
	map = AdventureMapBuilder.doc_example(_rules)
	map.objects[0].anchor = Vector2i(24, 2)
	assert_eq(_error_of(_through_json(map)), "objects[0].at: expected a point inside 24x16")


func test_from_dict_rejects_damaged_fields() -> void:
	var data := _through_json(AdventureMapBuilder.doc_example(_rules))
	data["terrain"] = "not base64!"
	data["seed"] = "99999999999999999999"
	data["objects"] = 5
	data.erase("guards")
	assert_eq(AdventureMapDef.from_dict(data).errors, PackedStringArray([
		"seed: expected a 64-bit integer as text", "objects: expected a list", "guards: missing",
		"terrain: expected 384 tiles"]))
	assert_false(AdventureMapDef.from_dict({}).is_ok())


func test_ascii_shows_the_doc_example() -> void:
	var map := AdventureMapBuilder.doc_example(_rules)
	assert_eq(AdventureMapAscii.feature_rows(map, _rules), PackedStringArray(AdventureMapBuilder.DOC_FEATURES))
	assert_eq(AdventureMapAscii.territory_rows(map)[3], "^AAAAAAAAAABBBBBBBBBBBB^")
	var crossing := AdventureMapBuilder.crossing_example(_rules)
	assert_eq(AdventureMapAscii.feature_rows(crossing, _rules),
			PackedStringArray(AdventureMapBuilder.CROSSING_FEATURES))


func test_blocked_tiles_have_a_nearest_territory() -> void:
	var map := AdventureMapBuilder.crossing_example(_rules)
	var nearest := AdventureMapGraph.nearest_territory(map.size, map.territory)
	assert_eq([nearest[map.index(Vector2i(2, 1))], nearest[map.index(Vector2i(12, 1))]], [0, 1], "their own")
	assert_eq([nearest[map.index(Vector2i(8, 1))], nearest[map.index(Vector2i(9, 1))]], [0, 1], "the ridge's halves")
	var nobody := PackedByteArray([AdventureMapDef.NO_TERRITORY, AdventureMapDef.NO_TERRITORY])
	assert_eq(AdventureMapGraph.nearest_territory(Vector2i(2, 1), nobody), nobody, "no land at all")
