extends GutTest
## The compressed map file (strategic-map-generation.md §7): exact round trips, and an error value for anything that
## isn't a good map file.

const FOLDER := "user://test_maps"
const PATH := FOLDER + "/x.mwmap"

var _rules := AdventureRules.load_default()


func after_all() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	if DirAccess.dir_exists_absolute(FOLDER):
		DirAccess.remove_absolute(FOLDER)


func _bytes() -> PackedByteArray:
	return AdventureMapCodec.encode(AdventureMapBuilder.doc_example(_rules))


func _assert_error(bytes: PackedByteArray, message: String) -> void:
	assert_eq(AdventureMapCodec.decode(bytes).errors, PackedStringArray([message]))


func test_round_trip() -> void:
	for map: AdventureMapDef in [AdventureMapBuilder.doc_example(_rules), AdventureMapBuilder.crossing_example(_rules)]:
		var result := AdventureMapCodec.decode(AdventureMapCodec.encode(map))
		assert_eq(result.errors, PackedStringArray())
		assert_eq(result.value.to_dict(), map.to_dict())


func test_seed_round_trips_exactly() -> void:
	for seed_value: int in [9223372036854775807, -1, 0]:
		var map := AdventureMapBuilder.doc_example(_rules)
		map.seed = seed_value
		assert_eq(AdventureMapCodec.decode(AdventureMapCodec.encode(map)).value.seed, seed_value)


func test_decode_rejects_bad_files() -> void:
	_assert_error(PackedByteArray(), "not a map file")
	_assert_error("PNG".to_ascii_buffer(), "not a map file")
	_assert_error("this is some other file, longer than the header of a map file".to_ascii_buffer(), "not a map file")
	var bytes := _bytes()
	_assert_error(bytes.slice(0, bytes.size() / 2), "the map file is damaged")
	_assert_error(bytes.slice(0, AdventureMapCodec.HEADER_SIZE), "the map file is damaged")
	bytes[bytes.size() - 5] ^= 1
	_assert_error(bytes, "the map file is damaged")
	bytes = _bytes()
	bytes.encode_u16(4, 2)
	_assert_error(bytes, "map file version 2 is not supported (expected 1)")
	bytes = _bytes()
	bytes.encode_u32(6, 5 * 1024 * 1024)
	_assert_error(bytes, "the map is too large (5242880 bytes, at most 4194304)")


func test_a_flipped_bit_anywhere_is_noticed() -> void:
	var good := _bytes()
	var unnoticed := PackedInt32Array()
	for i in good.size():
		var bytes := good.duplicate()
		bytes[i] ^= 4
		if AdventureMapCodec.decode(bytes).is_ok():
			unnoticed.append(i)
	assert_eq(unnoticed, PackedInt32Array())


func test_decode_reports_what_is_wrong_inside_the_map() -> void:
	var map := AdventureMapBuilder.doc_example(_rules)
	map.territories[0].region = 3
	_assert_error(AdventureMapCodec.encode(map), "territories[0].region: expected an integer from 0 to 0")


func test_content_hash_is_stable() -> void:
	var hash_of := func(map: AdventureMapDef) -> String: return AdventureMapCodec.content_hash(map)
	var first: String = hash_of.call(AdventureMapBuilder.doc_example(_rules))
	assert_eq(first.length(), 64)
	assert_eq(hash_of.call(AdventureMapBuilder.doc_example(_rules)), first)
	assert_eq(hash_of.call(AdventureMapCodec.decode(_bytes()).value), first, "saving doesn't change it")
	var moved := AdventureMapBuilder.doc_example(_rules)
	moved.objects[4].anchor += Vector2i(1, 0)
	assert_ne(hash_of.call(moved), first)


func test_write_and_read_file() -> void:
	var map := AdventureMapBuilder.doc_example(_rules)
	var written := AdventureMapFile.write(PATH, map)
	assert_eq(written.errors, PackedStringArray())
	assert_eq(written.value, _bytes().size(), "gives the file size")
	var read := AdventureMapFile.read(PATH)
	assert_eq(read.errors, PackedStringArray())
	assert_eq(read.value.to_dict(), map.to_dict())
	assert_eq(AdventureMapFile.EXTENSION, "mwmap")


func test_file_errors_are_values() -> void:
	assert_eq(AdventureMapFile.read(FOLDER + "/missing.mwmap").errors,
			PackedStringArray(["can't open user://test_maps/missing.mwmap: File not found"]))
	AdventureMapFile.write(PATH, AdventureMapBuilder.doc_example(_rules))
	var result := AdventureMapFile.write(PATH + "/inside_a_file.mwmap", AdventureMapBuilder.doc_example(_rules))
	assert_false(result.is_ok())
	assert_true(result.errors[0].begins_with("can't write user://test_maps/x.mwmap/inside_a_file.mwmap"))
