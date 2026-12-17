extends GutTest
## UnitVisualCatalog: unit type -> visual def by id, upgrades inherit the nearest ancestor's visual.


func _visual(unit_id: StringName) -> UnitVisualDef:
	var def := UnitVisualDef.new()
	def.unit_id = unit_id
	return def


func _unit(id: StringName, parent: UnitDef = null) -> UnitDef:
	var def := UnitDef.create(id, {}, [])
	def.parent = parent
	return def


func _catalog(visuals: Array) -> UnitVisualCatalog:
	var r := UnitVisualCatalog.from_defs(visuals)
	assert_true(r.is_ok(), str(r.errors))
	return r.value


func test_lookup_by_id() -> void:
	var magi := _visual(&"magi")
	assert_eq(_catalog([magi]).visual_for(_unit(&"magi")), magi)


func test_an_upgrade_without_its_own_visual_uses_its_base() -> void:
	var magi := _visual(&"magi")
	var base := _unit(&"magi")
	var upgrade := _unit(&"magi_adept", _unit(&"magi_mid", base))
	assert_eq(_catalog([magi]).visual_for(upgrade), magi)


func test_an_own_visual_overrides_the_base() -> void:
	var magi := _visual(&"magi")
	var adept := _visual(&"magi_adept")
	assert_eq(_catalog([magi, adept]).visual_for(_unit(&"magi_adept", _unit(&"magi"))), adept)


func test_no_visual_anywhere_is_null() -> void:
	assert_null(_catalog([_visual(&"magi")]).visual_for(_unit(&"trooper")))
	assert_null(_catalog([]).visual_for(null))


func test_duplicate_unit_id_fails() -> void:
	var r := UnitVisualCatalog.from_defs([_visual(&"magi"), _visual(&"magi")])
	assert_false(r.is_ok())
	assert_string_contains("\n".join(r.errors), "magi")


func test_ids_are_sorted_by_text() -> void:
	assert_eq(_catalog([_visual(&"zed"), _visual(&"alpha")]).ids(), [&"alpha", &"zed"])


func test_shipped_catalog_loads() -> void:
	assert_not_null(UnitVisualCatalog.load_default())
