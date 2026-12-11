extends GutTest
## Tag definitions (docs/design/tags.md §1–§2).


func _defs(extra: Array[TagDef]) -> Array[TagDef]:
	var defs: Array[TagDef] = []
	for id in CombatTags.REQUIRED:
		defs.append(TagDef.create(id))
	defs.append_array(extra)
	return defs


func test_shipped_catalog_is_valid() -> void:
	var catalog: TagCatalog = load(RulesData.DEFAULT_TAG_CATALOG)
	assert_eq(catalog.validate(), PackedStringArray())


func test_fixture_catalog_is_valid() -> void:
	assert_eq(TagFixtures.catalog().validate(), PackedStringArray())


func test_duplicate_id_is_an_error() -> void:
	var catalog := TagCatalog.create(_defs([TagDef.create(&"a"), TagDef.create(&"a")]))
	assert_string_contains("\n".join(catalog.validate()), "duplicate tag id 'a'")


func test_unknown_grant_is_an_error() -> void:
	var catalog := TagCatalog.create(_defs([TagDef.create(&"a", [&"nope"])]))
	assert_string_contains("\n".join(catalog.validate()), "grants unknown tag 'nope'")


func test_grant_cycle_is_an_error() -> void:
	var catalog := TagCatalog.create(_defs([TagDef.create(&"a", [&"b"]), TagDef.create(&"b", [&"c"]),
		TagDef.create(&"c", [&"a"])]))
	assert_string_contains("\n".join(catalog.validate()), "cycle")


func test_self_grant_is_a_cycle() -> void:
	var catalog := TagCatalog.create(_defs([TagDef.create(&"a", [&"a"])]))
	assert_string_contains("\n".join(catalog.validate()), "cycle")


func test_missing_required_tag_is_an_error() -> void:
	var defs: Array[TagDef] = [TagDef.create(&"attack"), TagDef.create(&"melee")]
	assert_string_contains("\n".join(TagCatalog.create(defs).validate()), "required tag 'ranged' is missing")


func test_empty_id_is_an_error() -> void:
	assert_string_contains("\n".join(TagCatalog.create(_defs([TagDef.create(&"")])).validate()), "without id")
