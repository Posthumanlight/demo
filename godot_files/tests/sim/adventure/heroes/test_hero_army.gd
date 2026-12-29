extends GutTest
## A hero's army (docs/strategic design/armies.md §1).

var _rules := ArmyFixtures.rules()


func _full() -> HeroArmy:
	var army := HeroArmy.new()
	for i in ArmyStack.MAX_STACKS:
		army.add(StringName("unit_%d" % i), 3)
	return army


func test_units_of_a_type_stay_together() -> void:
	var army := HeroArmy.new()
	army.add(&"weak", 3)
	army.add(&"strong", 1)
	army.add(&"weak", 4)
	assert_eq(army.stacks.map(func(stack: ArmyStack) -> Array: return [stack.unit_id, stack.count]), [[&"weak", 7], [&"strong", 1]])


func test_seven_places() -> void:
	var army := _full()
	assert_eq(army.stacks.size(), 7)
	assert_false(army.has_room(&"weak", 1))
	assert_true(army.has_room(&"unit_3", 1))
	army.stacks.pop_back()
	assert_true(army.has_room(&"weak", 1))


func test_a_stack_has_a_limit() -> void:
	var army := HeroArmy.new()
	assert_false(army.has_room(&"weak", ArmyStack.MAX_COUNT + 1))
	army.add(&"weak", ArmyStack.MAX_COUNT - 1)
	assert_true(army.has_room(&"weak", 1))
	assert_false(army.has_room(&"weak", 2))


func _read(stacks: Array, rules := _rules) -> PackedStringArray:
	var reader := JsonReader.of({"army": stacks})
	HeroArmy.read(reader, "army", rules)
	return reader.errors()


func test_mistakes_are_reported() -> void:
	assert_eq(_read([{"unit": "weak", "count": 3}]), PackedStringArray())
	assert_eq(_read([{"unit": "ghost", "count": 3}]), PackedStringArray(["army[0].unit: unknown unit 'ghost'"]))
	var powers := {}
	for i in 8:
		powers["unit_%d" % i] = 10
	var many := powers.keys().map(func(id: String) -> Dictionary: return {"unit": id, "count": 1})
	assert_eq(_read(many, ArmyFixtures.rules(powers)), PackedStringArray(["army: more than 7 stacks"]))
