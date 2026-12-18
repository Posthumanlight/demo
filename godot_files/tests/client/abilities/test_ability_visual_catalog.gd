extends GutTest
## AbilityVisualCatalog: ability id -> how the ability looks (docs/design/vfx.md).


func _visual(id: StringName) -> AbilityVisualDef:
	var visual := AbilityVisualDef.new()
	visual.ability_id = id
	return visual


func test_lookup_by_ability_id() -> void:
	var bolt := _visual(&"bolt")
	var catalog: AbilityVisualCatalog = AbilityVisualCatalog.from_defs([bolt]).value
	assert_eq(catalog.visual_for(&"bolt"), bolt)
	assert_null(catalog.visual_for(&"quake"))


func test_duplicate_ability_visuals_fail() -> void:
	var r := AbilityVisualCatalog.from_defs([_visual(&"bolt"), _visual(&"bolt")])
	assert_false(r.is_ok())
	assert_string_contains("\n".join(r.errors), "bolt")


func test_shipped_catalog_loads() -> void:
	assert_not_null(AbilityVisualCatalog.load_default())


func test_shipped_ability_visuals_name_real_abilities() -> void:
	var abilities: Dictionary = ContentIndex.paths_by_stem("res://data/abilities/").value
	for id in AbilityVisualCatalog.load_default().ids():
		assert_true(abilities.has(id), "ability visual '%s' names no ability" % id)
	pass_test("every shipped ability visual names a shipped ability")
