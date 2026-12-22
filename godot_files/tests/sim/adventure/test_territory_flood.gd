extends GutTest
## The part of each territory that is connected to its seed.


func test_flood_stays_inside_each_territory() -> void:
	# A A . B
	# . A B B
	# A . . B
	const N := AdventureMapDef.NO_TERRITORY
	var owner := PackedByteArray([0, 0, N, 1, N, 0, 1, 1, 0, N, N, 1])
	var reached := TerritoryFlood.run(Vector2i(4, 3), owner, PackedInt32Array([0, 11]))
	assert_eq(reached, PackedByteArray([1, 1, 0, 1, 0, 1, 1, 1, 1, 0, 0, 1]), "A's lower tile connects diagonally")


func test_unreached_parts_and_seeds_without_territory() -> void:
	const N := AdventureMapDef.NO_TERRITORY
	var owner := PackedByteArray([0, N, 0, 1, N, 1])
	assert_eq(TerritoryFlood.run(Vector2i(6, 1), owner, PackedInt32Array([0, 1])),
			PackedByteArray([1, 0, 0, 0, 0, 0]))
