extends GutTest
## ContentIndex: the one recursive scan of content folders (units, visuals, models).

const ROOT := "res://tests/fixtures/content/"
const DUP_ROOT := "res://tests/fixtures/content_dup/"


func test_files_are_recursive_and_sorted() -> void:
	assert_eq(ContentIndex.files(ROOT), PackedStringArray([ROOT + "a/b/one.tres", ROOT + "a/two.tres"]))


func test_only_the_requested_extension_is_listed() -> void:
	for path in ContentIndex.files(ROOT):
		assert_true(path.ends_with(".tres"), path)
	assert_eq(ContentIndex.files(ROOT, ".gdshader"), PackedStringArray([ROOT + "a/three.gdshader"]))


func test_sidecar_files_are_ignored() -> void:
	for path in ContentIndex.files(ROOT, ""):
		assert_false(path.ends_with(".uid") or path.ends_with(".import") or path.ends_with(".remap"), path)


func test_paths_by_stem() -> void:
	var r := ContentIndex.paths_by_stem(ROOT)
	assert_true(r.is_ok(), str(r.errors))
	var paths: Dictionary = r.value
	assert_eq(paths.get(&"one"), ROOT + "a/b/one.tres")
	assert_eq(paths.get(&"two"), ROOT + "a/two.tres")
	assert_eq(paths.size(), 2)


func test_duplicate_stem_fails() -> void:
	var r := ContentIndex.paths_by_stem(DUP_ROOT)
	assert_false(r.is_ok())
	var message := "\n".join(r.errors)
	assert_string_contains(message, DUP_ROOT + "x/same.tres")
	assert_string_contains(message, DUP_ROOT + "y/same.tres")


func test_missing_root_is_empty() -> void:
	assert_eq(ContentIndex.files("res://tests/fixtures/no_such_dir/"), PackedStringArray())
	assert_true(ContentIndex.paths_by_stem("res://tests/fixtures/no_such_dir/").is_ok())
