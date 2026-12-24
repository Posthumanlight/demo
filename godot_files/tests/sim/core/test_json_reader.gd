extends GutTest
## Strict JSON reading with exact error places (strategic-map-generation.md §3).


func _root(text: String) -> JsonReader:
	var result := JsonReader.parse(text)
	assert_true(result.is_ok(), "%s" % [result.errors])
	return result.value


func test_reads_fields() -> void:
	var root := _root('{"id": "duel", "guard": 3, "at": [15, 50]}')
	assert_eq(root.string_field("id"), "duel")
	assert_eq(root.int_field("guard", 0, 5), 3)
	assert_eq(root.point_field("at", 0, 100), Vector2i(15, 50))
	root.finish()
	assert_eq(root.errors(), PackedStringArray())


func test_int_field_reports_path_and_range() -> void:
	var root := _root('{"regions": [{"guard": 1}, {"guard": 6}, {"guard": 1.5}, {"guard": "x"}]}')
	for region in root.objects("regions"):
		region.int_field("guard", 0, 5)
	assert_eq(root.errors(), PackedStringArray([
		"regions[1].guard: expected an integer from 0 to 5",
		"regions[2].guard: expected an integer from 0 to 5",
		"regions[3].guard: expected an integer from 0 to 5",
	]))


func test_point_field_message() -> void:
	var root := _root('{"regions": [{"at": [1, 2]}, {"at": [1, 2]}, {"at": [15]}, {"at": [15, 101]}]}')
	for region in root.objects("regions"):
		region.point_field("at", 0, 100)
	assert_eq(root.errors(), PackedStringArray([
		"regions[2].at: expected 2 integers from 0 to 100",
		"regions[3].at: expected 2 integers from 0 to 100",
	]))


func test_missing_fields_and_defaults() -> void:
	var root := _root('{"empty": ""}')
	assert_eq(root.int_field("start", 1, 8, 0), 0, "a default is used as is")
	assert_eq(root.string_field("description", ""), "")
	root.int_field("format", 1, 1)
	root.string_field("name")
	root.string_field("empty")
	root.objects("regions")
	assert_eq(root.errors(), PackedStringArray([
		"format: missing", "name: missing", "empty: expected a non-empty text", "regions: missing"]))


func test_unknown_key_is_reported() -> void:
	var root := _root('{"regions": [{"guard": 1, "gaurd": 2}], "extra": 0}')
	for region in root.objects("regions"):
		region.int_field("guard", 0, 5)
		region.finish()
	root.finish()
	assert_eq(root.errors(), PackedStringArray(["regions[0]: unknown key 'gaurd'", "unknown key 'extra'"]))


func test_range_field_accepts_number_or_pair() -> void:
	var root := _root('{"a": 4, "b": [3, 5], "c": [5, 3], "d": [1, 99]}')
	assert_eq(root.range_field("a", 0, 12), Vector2i(4, 4))
	assert_eq(root.range_field("b", 0, 12), Vector2i(3, 5))
	root.range_field("c", 0, 12)
	root.range_field("d", 0, 12)
	assert_eq(root.errors(), PackedStringArray([
		"c: expected an integer or [min, max] from 0 to 12",
		"d: expected an integer or [min, max] from 0 to 12",
	]))


func test_objects_must_be_a_list_of_objects() -> void:
	var root := _root('{"a": {}, "b": [{}, 3]}')
	root.objects("a")
	root.objects("b")
	assert_eq(root.errors(), PackedStringArray(["a: expected a list", "b[1]: expected an object"]))


func test_bad_json_reports_the_line() -> void:
	var result := JsonReader.parse('{\n"a": 1,\n"b": ,\n"c": 2}')
	assert_false(result.is_ok())
	assert_string_contains(result.errors[0], "line 3")


func test_root_must_be_an_object() -> void:
	assert_eq(JsonReader.parse("[1]").errors, PackedStringArray(["expected an object at the top level"]))


func test_cells_must_lie_inside_the_grid() -> void:
	var reader := JsonReader.of({"at": [3.0, 1], "out": [4, 1], "cells": [[1, 2], [3.0, 0]], "bad": [[1, 3]], "no": 5})
	var size := Vector2i(4, 3)
	assert_eq(reader.cell_field("at", size), Vector2i(3, 1))
	assert_eq(reader.cells_field("cells", size), [Vector2i(1, 2), Vector2i(3, 0)] as Array[Vector2i])
	assert_eq(reader.errors(), PackedStringArray())
	reader.cell_field("out", size)
	reader.cells_field("bad", size)
	reader.cells_field("no", size)
	assert_eq(reader.errors(), PackedStringArray([
		"out: expected a point inside 4x3", "bad: expected a list of points inside 4x3",
		"no: expected a list of points inside 4x3"]))


func test_ints_field() -> void:
	var reader := JsonReader.of({"ids": [3, 1.0], "bad": [1, 9], "no": 4, "text": ["1"]})
	assert_eq(reader.ints_field("ids", 1, 5), PackedInt32Array([3, 1]))
	for key: String in ["bad", "no", "text"]:
		assert_eq(reader.ints_field(key, 1, 5), PackedInt32Array())
	assert_eq(reader.errors(), PackedStringArray(["bad: expected a list of integers from 1 to 5",
		"no: expected a list of integers from 1 to 5", "text: expected a list of integers from 1 to 5"]))


func test_dict_and_decoded_fields() -> void:
	var codec := SimTypeCodec.new(1).register(&"n", func(d: Dictionary) -> int: return int(d["value"]))
	var reader := JsonReader.of({"part": {"a": 1}, "no": 3, "items": [{"type": "n", "v": 1, "value": 5}],
		"bad": [{"type": "x", "v": 1}], "mixed": [1]})
	assert_eq(reader.dict_field("part"), {"a": 1})
	assert_eq(reader.dict_field("no"), {})
	assert_eq(reader.decoded_field("items", codec), [5])
	assert_eq(reader.decoded_field("bad", codec), [])
	assert_eq(reader.decoded_field("mixed", codec), [])
	assert_eq(reader.errors(), PackedStringArray(["no: expected an object", "bad: item 0: unknown type 'x'",
		"mixed: expected a list of objects"]))


func test_texts_field() -> void:
	var reader := JsonReader.of({"ids": ["a", "b"], "bad": ["a", 5]})
	assert_eq(reader.texts_field("ids"), PackedStringArray(["a", "b"]))
	assert_eq(reader.texts_field("bad"), PackedStringArray())
	assert_eq(reader.errors(), PackedStringArray(["bad: expected a list of non-empty texts"]))


func test_int64_field_keeps_every_bit() -> void:
	var values := {"max": "9223372036854775807", "min": "-9223372036854775808", "zero": "0"}
	var reader := JsonReader.of(values)
	assert_eq(reader.int64_field("max"), 9223372036854775807)
	assert_eq(reader.int64_field("min"), -9223372036854775807 - 1)
	assert_eq(reader.int64_field("zero"), 0)
	assert_eq(reader.errors(), PackedStringArray())
	for bad: Variant in ["9223372036854775808", "-9223372036854775809", "12a", "", "-", 5.0]:
		var bad_reader := JsonReader.of({"seed": bad})
		assert_eq(bad_reader.int64_field("seed"), 0)
		assert_eq(bad_reader.errors(), PackedStringArray(["seed: expected a 64-bit integer as text"]), str(bad))
