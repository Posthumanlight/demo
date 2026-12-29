extends GutTest
## What the preview says about a tapped tile (strategic-map-generation.md §8).

var _rules := AdventureRules.load_default()


## The doc example with its gold mine guarded by 12 assassins, strength 250.
func _map() -> AdventureMapDef:
	var map := AdventureMapBuilder.doc_example(_rules)
	map.guards[0].object_id = 5
	map.guards[0].cell = Vector2i(18, 3)
	map.guards[0].strength = 250
	ArmyFixtures.set_army(map.guards[0], [[&"assassin", 12]])
	return map


func _describe(cell: Vector2i, map := _map()) -> PackedStringArray:
	return MapInspector.describe(map, _rules, cell)


func test_a_guarded_site() -> void:
	var lines := _describe(Vector2i(17, 2))
	assert_eq(lines[0], "Gold mine")
	for line in ["500 gold per day", "Claim: 1000 gold, 20 manpower", "Guarded: Assassin x12 (strength 250)",
			"Territory B, R 2"]:
		assert_has(lines, line)


func test_a_guard() -> void:
	assert_eq(_describe(Vector2i(18, 3)), PackedStringArray(["Guard", "Assassin x12", "Strength 250", "Guards: Gold mine",
			"Territory B, R 2"]))


func test_plain_land() -> void:
	assert_eq(_describe(Vector2i(1, 1)), PackedStringArray(["Grass", "Territory A, R 2"]))
	assert_eq(_describe(Vector2i(4, 6))[0], "Road")


func test_impassable_land_belongs_to_nobody() -> void:
	assert_eq(_describe(Vector2i(0, 0)), PackedStringArray(["Mountain", "Impassable"]))


func test_a_crossing() -> void:
	var map := AdventureMapBuilder.crossing_example(_rules)
	ArmyFixtures.set_army(map.guards[0], [[&"katafractes", 8], [&"assassin", 12]])
	assert_eq(_describe(Vector2i(6, 3), map), PackedStringArray(["Grass", "Crossing from West to East",
			"Guarded: Katafractes x8, Assassin x12 (strength 600)", "Territory A, West"]))
	assert_eq(_describe(Vector2i(8, 4), map), PackedStringArray(["Guard", "Katafractes x8, Assassin x12", "Strength 600",
			"Crossing from West to East", "Territory A, West"]))


func test_outside_the_map() -> void:
	assert_eq(_describe(Vector2i(-1, 3)), PackedStringArray())
	assert_eq(_describe(Vector2i(24, 0)), PackedStringArray())
