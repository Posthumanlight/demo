extends GutTest
## The hand-made table of unit powers (docs/strategic design/neutrals.md §2).

const TEXT := "{\"version\": 1, \"power\": {\"b\": 12, \"a\": 3}}"


func _errors(text: String) -> PackedStringArray:
	return UnitPowerTable.parse(text).errors


func test_reads_a_table() -> void:
	var table: UnitPowerTable = UnitPowerTable.parse(TEXT).value
	assert_eq([table.power_of(&"a"), table.power_of(&"b"), table.power_of(&"c")], [3, 12, 0])
	assert_eq(table.ids(), [&"a", &"b"] as Array[StringName])
	assert_eq(table.validate([&"b", &"a"]), PackedStringArray())


func test_a_table_must_list_every_unit_and_no_other() -> void:
	var table: UnitPowerTable = UnitPowerTable.parse(TEXT).value
	assert_eq(table.validate([&"a", &"newcomer"]), PackedStringArray([
		"unit power: 'newcomer' has no power (run tools/unit_power.gd)", "unit power: unknown unit 'b'"]))


func test_mistakes_name_the_unit() -> void:
	for value: String in ["0", "2.5", "\"many\"", "100001"]:
		assert_eq(_errors("{\"version\": 1, \"power\": {\"assassin\": %s}}" % value),
				PackedStringArray(["unit power: assassin: expected an integer from 1 to 100000"]), value)


## JSON itself would quietly keep the last one.
func test_a_unit_listed_twice_is_reported() -> void:
	assert_eq(_errors("{\"version\": 1, \"power\": {\"a\": 99, \"b\": 3, \"a\" : 50}}"),
			PackedStringArray(["unit power: 'a' is listed twice"]))


func test_a_broken_file_is_reported() -> void:
	assert_string_contains(_errors("{\"version\": 1, \"power\": {\"a\": 3,, }}")[0], "unit power: not valid JSON, line 1")
	assert_eq(_errors("{\"version\": 2, \"power\": {}}"), PackedStringArray(["unit power: version: expected an integer from 1 to 1"]))
	assert_eq(_errors("{\"version\": 1, \"powers\": {}}"), PackedStringArray(["unit power: power: missing",
			"unit power: unknown key 'powers'"]))
	assert_eq(UnitPowerTable.parse("").is_ok(), false, "an unreadable file")


func test_the_shipped_table_lists_the_shipped_units() -> void:
	var table: UnitPowerTable = UnitPowerTable.parse(FileAccess.get_file_as_string(UnitPowerTable.PATH)).value
	assert_not_null(table)
	var ids: Array[StringName] = []
	ids.assign(ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value.keys())
	assert_eq(table.validate(ids), PackedStringArray())
