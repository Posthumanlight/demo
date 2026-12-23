extends GutTest
## Blocked land divided into barriers that are each one thing (strategic-map-generation.md §5.1).

const NONE := AdventureMapDef.NO_TERRITORY

var _rules := AdventureRules.load_default()


## Rows: A = territory 0, B = 1…, ^ = blocked land, # = the map's edge.
func _find(rows: Array[String]) -> Array[PackedInt32Array]:
	var territory := PackedByteArray()
	var region := PackedByteArray()
	for row in rows:
		for mark in row:
			territory.append(mark.unicode_at(0) - "A".unicode_at(0) if mark >= "A" and mark <= "Z" else NONE)
			region.append(NONE if mark == "#" else 0)
	return BarrierStretches.find(Vector2i(rows[0].length(), rows.size()), territory, region)


func _sizes(stretches: Array[PackedInt32Array]) -> Array:
	return stretches.map(func(stretch: PackedInt32Array) -> int: return stretch.size())


func test_a_border_ridge_is_one_stretch() -> void:
	var stretches := _find([
		"AAAA^BBBB",
		"AAAA^BBBB",
		"AAA^^BBBB",
		"AAAA^^BBB",
		"AAAA^BBBB",
	])
	assert_eq(_sizes(stretches), [7])
	assert_eq(stretches[0], PackedInt32Array([4, 13, 21, 22, 31, 32, 40]), "row-major")


func test_a_wall_two_tiles_thick_is_one_stretch() -> void:
	assert_eq(_sizes(_find(["AAA^^BBB", "AAA^^BBB", "AAA^^BBB"])), [6])


func test_different_neighbours_make_different_stretches() -> void:
	var stretches := _find([
		"AAAAAAA^BBBBBBB",
		"AAAAAAA^BBBBBBB",
		"AAAAAAA^BBBBBBB",
		"AAAAAAA^BBBBBBB",
		"AAAAAAA^BBBBBBB",
		"AAAAAAA^BBBBBBB",
		"^^^^^^^^^^^^^^^",
		"CCCCCCCCCCCCCCC",
	])
	assert_eq(stretches.size(), 3, "A|B, A|C and B|C")
	var tiles := 0
	for size: int in _sizes(stretches):
		assert_gte(size, BarrierStretches.MIN_TILES)
		tiles += size
	assert_eq(tiles, 6 + 15)


func test_small_stretches_join_a_neighbour() -> void:
	# Three loose tiles inside A beside the wall of twelve.
	assert_eq(_sizes(_find([
		"AAAAAA^BBB", "AAAAAA^BBB", "AAAAAA^BBB", "AAAAAA^BBB", "AAA^^^^BBB", "AAAAAA^BBB",
		"AAAAAA^BBB", "AAAAAA^BBB", "AAAAAA^BBB", "AAAAAA^BBB", "AAAAAA^BBB", "AAAAAA^BBB"])), [15])


func test_a_lonely_rock_stays_a_stretch() -> void:
	assert_eq(_sizes(_find(["AAAAA", "AA^AA", "AAAAA"])), [1])


func test_the_edge_of_the_map_is_left_out() -> void:
	assert_eq(_sizes(_find(["#######", "#AA^BB#", "#AA^BB#", "#######"])), [2])


func test_the_largest_stretch_comes_first() -> void:
	assert_eq(_sizes(_find([
		"AAAAAAAAAAAAAAAA",
		"A^^^^^AAA^^^^^^A",
		"AAAAAAAAAAAAAAAA",
	])), [6, 5])


func test_every_blocked_inner_tile_is_in_one_stretch() -> void:
	var duel := WorldGenFixtures.shipped(&"border_duel", _rules)
	for seed_value in range(1, 6):
		var ctx := WorldGenFixtures.run(duel, seed_value, _rules, WorldGenFixtures.pipeline(7))
		var times := ctx.layer(0)
		for stretch in BarrierStretches.find(ctx.size, ctx.territory_of, ctx.region_of):
			for tile in stretch:
				times[tile] += 1
		var wrong := 0
		for tile in times.size():
			var blocked := ctx.territory_of[tile] == NONE and ctx.region_of[tile] != NONE
			wrong += int(times[tile] != int(blocked))
		assert_eq(wrong, 0, "seed %d" % seed_value)


func test_a_stretch_belongs_to_the_region_with_most_of_its_tiles() -> void:
	var region := PackedByteArray([1, 0, 1, 0, 1, 2])
	assert_eq(BarrierStretches.region_of(PackedInt32Array([0, 1, 2, 5]), region), 1)
	assert_eq(BarrierStretches.region_of(PackedInt32Array([0, 1]), region), 0, "a tie: the lower region")
