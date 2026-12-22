extends GutTest
## What the preview says about a tapped tile (strategic-map-generation.md §8).

var _rules := AdventureRules.load_default()


## The doc example with its gold mine guarded by strength 250.
func _map() -> AdventureMapDef:
	var map := AdventureMapBuilder.doc_example(_rules)
	map.guards[0].object_id = 5
	map.guards[0].cell = Vector2i(18, 3)
	map.guards[0].strength = 250
	return map


func _describe(cell: Vector2i, map := _map()) -> PackedStringArray:
	return MapInspector.describe(map, _rules, cell)


func test_a_guarded_site() -> void:
	var lines := _describe(Vector2i(17, 2))
	assert_eq(lines[0], "Gold mine")
	for line in ["500 gold per day", "Claim: 1000 gold, 20 manpower", "Guarded: strength 250", "Territory B, R 2"]:
		assert_has(lines, line)


func test_a_guard() -> void:
	assert_eq(_describe(Vector2i(18, 3)), PackedStringArray(["Guard", "Strength 250", "Guards: Gold mine",
			"Territory B, R 2"]))


func test_a_guard_with_a_fixed_army() -> void:
	var map := _map()
	var stack := GuardStack.new()
	stack.unit_id = &"assassin"
	stack.count = 12
	map.guards[0].stacks = [stack] as Array[GuardStack]
	assert_has(_describe(Vector2i(18, 3), map), "Army: 12 assassin")


func test_plain_land() -> void:
	assert_eq(_describe(Vector2i(1, 1)), PackedStringArray(["Grass", "Territory A, R 2"]))
	assert_eq(_describe(Vector2i(4, 6))[0], "Road")


func test_impassable_land_belongs_to_nobody() -> void:
	assert_eq(_describe(Vector2i(0, 0)), PackedStringArray(["Mountain", "Impassable"]))


func test_a_crossing() -> void:
	var map := AdventureMapBuilder.crossing_example(_rules)
	assert_eq(_describe(Vector2i(6, 3), map), PackedStringArray(["Grass", "Crossing from West to East",
			"Guarded: strength 600", "Territory A, West"]))
	assert_eq(_describe(Vector2i(8, 4), map), PackedStringArray(["Guard", "Strength 600",
			"Crossing from West to East", "Territory A, West"]))


func test_outside_the_map() -> void:
	assert_eq(_describe(Vector2i(-1, 3)), PackedStringArray())
	assert_eq(_describe(Vector2i(24, 0)), PackedStringArray())
