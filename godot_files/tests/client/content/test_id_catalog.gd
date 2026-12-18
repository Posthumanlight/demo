extends GutTest
## IdCatalog: client defs indexed by an id property; duplicates fail.


func _def(id: StringName) -> UnitVisualDef:
	var def := UnitVisualDef.new()
	def.unit_id = id
	return def


func test_indexes_defs_by_their_key() -> void:
	var a := _def(&"a")
	var b := _def(&"b")
	var r := IdCatalog.build([a, b], &"unit_id", "visuals")
	assert_true(r.is_ok())
	assert_eq(r.value[&"a"], a)
	assert_eq(r.value[&"b"], b)


func test_id_catalog_rejects_duplicates() -> void:
	var r := IdCatalog.build([_def(&"a"), _def(&"a")], &"unit_id", "visuals")
	assert_false(r.is_ok())
	assert_eq(r.errors, PackedStringArray(["two visuals for 'a'"]))
