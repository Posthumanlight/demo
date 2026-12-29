extends GutTest
## The hand-made table of mercenary prices (docs/strategic design/armies.md §2). How such tables are read is tested in
## test_unit_power_table.gd.

const TEXT := "{\"version\": 1, \"gold\": {\"b\": 120, \"a\": 30}}"


func test_reads_a_table() -> void:
	var table: UnitPriceTable = UnitPriceTable.parse(TEXT).value
	assert_eq([table.number_of(&"a"), table.number_of(&"b"), table.number_of(&"c")], [30, 120, 0])


func test_mistakes_name_the_table_and_the_unit() -> void:
	var table: UnitPriceTable = UnitPriceTable.parse(TEXT).value
	assert_eq(table.validate([&"a", &"newcomer"]), PackedStringArray([
		"unit prices: 'newcomer' has no price (run tools/unit_power.gd)", "unit prices: unknown unit 'b'"]))
	assert_eq(UnitPriceTable.parse("{\"version\": 1, \"gold\": {\"a\": 0}}").errors,
			PackedStringArray(["unit prices: a: expected an integer from 1 to 100000"]))


func test_the_shipped_table_lists_the_shipped_units() -> void:
	var table: UnitPriceTable = UnitPriceTable.parse(FileAccess.get_file_as_string(UnitPriceTable.PATH)).value
	assert_not_null(table)
	var ids: Array[StringName] = []
	ids.assign(ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value.keys())
	assert_eq(table.validate(ids), PackedStringArray())
