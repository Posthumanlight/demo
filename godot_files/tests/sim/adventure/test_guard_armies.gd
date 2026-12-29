extends GutTest
## Which units a neutral guard is made of (docs/strategic design/neutrals.md §3).

var _rules := ArmyFixtures.rules()
var _map := AdventureMapDef.new()


func before_each() -> void:
	_map.seed = 1


func _army(id: int, strength: int, rules := _rules) -> Array[ArmyStack]:
	return GuardArmies.of(_map, rules, ArmyFixtures.guard(id, strength))


func _worth(army: Array[ArmyStack]) -> int:
	return army.reduce(func(sum: int, stack: ArmyStack) -> int:
		return sum + stack.count * _rules.unit_power(stack.unit_id), 0)


func _text(army: Array[ArmyStack]) -> String:
	return ", ".join(army.map(func(stack: ArmyStack) -> String: return "%d %s" % [stack.count, stack.unit_id]))


## How many of `guards` guards have 1, 2, 3, … unit types.
func _sizes(strength: int, guards: int, rules := _rules) -> Dictionary:
	var out := {}
	for id in range(1, guards + 1):
		var size := _army(id, strength, rules).size()
		out[size] = out.get(size, 0) + 1
	return out


func test_exact_stacks_win() -> void:
	var guard := ArmyFixtures.guard(1, 250)
	ArmyFixtures.set_army(guard, [[&"weak", 3], [&"mighty", 1]])
	assert_eq(_text(GuardArmies.of(_map, _rules, guard)), "3 weak, 1 mighty", "in their own order")


func test_same_guard_same_army() -> void:
	var first := range(1, 60).map(func(id: int) -> String: return _text(_army(id, 900)))
	var again := range(1, 60).map(func(id: int) -> String: return _text(_army(id, 900)))
	assert_eq(first, again)
	_map.seed = 2
	assert_ne(range(1, 60).map(func(id: int) -> String: return _text(_army(id, 900))), first, "another map, other armies")


func test_a_saved_map_keeps_its_armies() -> void:
	var shipped := AdventureRules.load_default()
	var map := MatchFixtures.three_homes(shipped)
	map.seed = -7
	var opened: AdventureMapDef = AdventureMapDef.from_dict(JSON.parse_string(JSON.stringify(map.to_dict()))).value
	assert_eq(_text(GuardArmies.of(opened, shipped, opened.guards[0])), _text(GuardArmies.of(map, shipped, map.guards[0])))


func test_army_is_worth_its_strength() -> void:
	var wrong := []
	for strength in range(130, 1001, 10):
		for id in range(1, 21):
			var army := _army(id, strength)
			if absi(_worth(army) - strength) * 100 > 15 * strength:
				wrong.append([strength, _text(army)])
			for stack in army:
				if stack.count < 5 or stack.count > 40:
					wrong.append([strength, _text(army)])
	assert_eq(wrong, [])


func test_weak_guards_are_weak_units_and_strong_ones_strong() -> void:
	var units := func(strength: int) -> Array:
		var seen := {}
		for id in range(1, 200):
			for stack in _army(id, strength):
				seen[String(stack.unit_id)] = true
		var out := seen.keys()
		out.sort()
		return out
	assert_eq(units.call(130), ["fair", "strong", "weak"])
	assert_eq(units.call(250), ["fair", "mighty", "strong", "weak"])
	assert_eq(units.call(450), ["mighty", "strong"])


func test_every_strength_gets_an_army() -> void:
	assert_eq(_text(_army(1, 0)), "1 weak")
	assert_eq(_text(_army(1, 1)), "1 weak")
	assert_eq(_text(_army(1, 1000000)), "24390 mighty")
	assert_eq(_text(_army(1, AdventureGuard.MAX_STRENGTH, ArmyFixtures.rules({"tiny": 1}))), "%d tiny" % ArmyStack.MAX_COUNT)


func test_breakpoints() -> void:
	assert_eq(_sizes(499, 1000), {1: 1000})
	assert_eq(_sizes(500, 1000).keys().max(), 2)
	assert_eq(_sizes(799, 1000).keys().max(), 2)
	assert_eq(_sizes(800, 1000).keys().max(), 3)


func test_shares() -> void:
	var sizes := _sizes(900, 6000)
	assert_almost_eq(sizes[1] / 60.0, 90.0, 2.0)
	assert_almost_eq(sizes[2] / 60.0, 7.0, 2.0)
	assert_almost_eq(sizes[3] / 60.0, 3.0, 2.0)


func test_types_differ_and_the_strongest_leads() -> void:
	var mixed := 0
	for id in range(1, 400):
		var army := _army(id, 900)
		if army.size() < 2:
			continue
		mixed += 1
		for i in range(1, army.size()):
			assert_gt(_rules.unit_power(army[i - 1].unit_id), _rules.unit_power(army[i].unit_id))
	assert_gt(mixed, 10)


## The rows are data: an army can fill every place there is.
func test_seven_types_are_possible() -> void:
	var powers := {"a": 8, "b": 9, "c": 10, "d": 11, "e": 12, "f": 13, "g": 14}
	var rules := ArmyFixtures.rules(powers, [[1, 1, 0], [7, 1000000, 1000]])
	var army := _army(1, 1400, rules)
	assert_eq(_text(army), "14 g, 15 f, 17 e, 18 d, 20 c, 22 b, 25 a")


## Two fit, three were rolled.
func test_fewer_types_if_there_are_not_enough_units() -> void:
	var rules := ArmyFixtures.rules({"weak": 8, "mighty": 41}, [[1, 1, 0], [3, 1000000, 0]])
	assert_eq(_army(1, 600, rules).size(), 2)
