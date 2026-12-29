extends GutTest
## Starting values for unit powers and how the tool brings the table up to date (docs/strategic design/neutrals.md §2).

var _rules := RulesData.load_default()


func _type(id: StringName, stats: Dictionary) -> UnitType:
	return _rules.unit_types.get_type(UnitDef.create(id, stats)).value


func _of(stats: Dictionary) -> int:
	return UnitPowerFormula.of(_type(&"made_up", stats), _rules.stats)


func test_root_of_toughness_times_damage() -> void:
	assert_eq(_of({StatIds.HP: 20, StatIds.ATTACK: 5}), 10, "20 x 5 = 100")
	assert_eq(_of({StatIds.HP: 20, StatIds.ATTACK: 5, StatIds.DEFENCE: 100}), 14, "defence 100 halves damage: 200")


func test_critical_hits_count() -> void:
	assert_eq(_of({StatIds.HP: 20, StatIds.ATTACK: 5, StatIds.CRIT_CHANCE: 100, StatIds.CRIT_MULTIPLIER: 400}), 20, "x 4")


func test_never_below_one() -> void:
	assert_eq(_of({StatIds.HP: 10}), 1, "it can't attack")


func test_filling_in_keeps_hand_made_values() -> void:
	var units: Array[UnitType] = [_type(&"old", {StatIds.HP: 20, StatIds.ATTACK: 5}),
			_type(&"new", {StatIds.HP: 40, StatIds.ATTACK: 10})]
	var starting := UnitPowerFormula.starting(units, _rules.stats)
	assert_eq(starting, {&"old": 10, &"new": 20} as Dictionary[StringName, int])
	var table: UnitPowerTable = UnitPowerTable.parse("{\"version\": 1, \"power\": {\"old\": 77}}").value
	assert_eq(UnitTableUpdate.updated(table, starting, false, false).value, {&"old": 77, &"new": 20} as Dictionary[StringName, int])
	assert_eq(UnitTableUpdate.updated(table, starting, true, false).value, starting)


## A mistyped id must not cost the number behind it: nothing is dropped unless that is asked for.
func test_unknown_units_stop_the_tool() -> void:
	var starting: Dictionary[StringName, int] = {&"assassin": 10}
	var table: UnitPowerTable = UnitPowerTable.parse("{\"version\": 1, \"power\": {\"assasin\": 99}}").value
	var result := UnitTableUpdate.updated(table, starting, false, false)
	assert_eq(result.errors, PackedStringArray([
			"no unit 'assasin' (power 99): correct the id, or drop the line with --drop"]))
	assert_eq(UnitTableUpdate.updated(table, starting, true, false).is_ok(), false, "--all doesn't drop either")
	result = UnitTableUpdate.updated(table, starting, false, true)
	assert_eq(result.value, starting)


func test_the_text_reads_back() -> void:
	var text := UnitPowerTable.new().to_text({&"b": 2, &"a": 1})
	assert_eq(text, "{\n\t\"version\": 1,\n\t\"power\": {\n\t\t\"a\": 1,\n\t\t\"b\": 2\n\t}\n}\n")
	assert_eq((UnitPowerTable.parse(text).value as UnitPowerTable).power_of(&"b"), 2)


func test_a_price_starts_at_ten_times_the_power() -> void:
	assert_eq(UnitPriceFormula.starting({&"assassin": 26, &"weak": 1}), {&"assassin": 260, &"weak": 10} as Dictionary[StringName, int])
