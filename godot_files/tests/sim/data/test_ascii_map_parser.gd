extends GutTest

var open := TerrainDef.create(&"open", true, 1)
var wall := TerrainDef.create(&"high_wall", false, 1, TerrainDef.Sight.BLOCKS)
var legend: Dictionary[String, TerrainDef] = {".": open, "W": wall}


func test_parses_size_and_cells() -> void:
	var r := AsciiMapParser.parse(PackedStringArray(["..W", "W.."]), legend)
	assert_true(r.is_ok(), str(r.errors))
	var m: BattleMapDef = r.value
	assert_eq(m.width, 3)
	assert_eq(m.height, 2)
	assert_eq(m.terrain_at(Vector2i(2, 0)), wall)
	assert_eq(m.terrain_at(Vector2i(0, 1)), wall)
	assert_eq(m.terrain_at(Vector2i(1, 1)), open)
	assert_eq(m.validate().size(), 0)


func test_palette_only_contains_used_types_in_first_use_order() -> void:
	var r := AsciiMapParser.parse(PackedStringArray(["W."]), legend)
	var m: BattleMapDef = r.value
	assert_eq(m.terrain_types.size(), 2)
	assert_eq(m.terrain_types[0], wall)


func test_unknown_character_is_an_error() -> void:
	var r := AsciiMapParser.parse(PackedStringArray([".x."]), legend)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "'x'")


func test_ragged_rows_are_an_error() -> void:
	var r := AsciiMapParser.parse(PackedStringArray(["...", ".."]), legend)
	assert_false(r.is_ok())


func test_empty_input_is_an_error() -> void:
	var r := AsciiMapParser.parse(PackedStringArray(), legend)
	assert_false(r.is_ok())
