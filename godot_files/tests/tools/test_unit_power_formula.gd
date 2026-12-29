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
	var table: UnitPowerTable = UnitPowerTable.parse("{\"version\": 1, \"power\": {\"old\": 77, \"gone\": 5}}").value
	assert_eq(UnitPowerFormula.filled(table, units, _rules.stats, false), {&"old": 77, &"new": 20} as Dictionary[StringName, int])
	assert_eq(UnitPowerFormula.filled(table, units, _rules.stats, true), {&"old": 10, &"new": 20} as Dictionary[StringName, int])


func test_the_text_reads_back() -> void:
	var text := UnitPowerFormula.to_text({&"b": 2, &"a": 1})
	assert_eq(text, "{\n\t\"version\": 1,\n\t\"power\": {\n\t\t\"a\": 1,\n\t\t\"b\": 2\n\t}\n}\n")
	assert_eq((UnitPowerTable.parse(text).value as UnitPowerTable).power_of(&"b"), 2)
