extends GutTest
## Every shipped data file is valid against the shipped stat catalog.

const UNITS_DIR := "res://data/units/"


func test_every_unit_definition_compiles() -> void:
	var rules := RulesData.load_default()
	assert_not_null(rules)
	var files := Array(DirAccess.get_files_at(UNITS_DIR)).filter(func(f: String) -> bool: return f.ends_with(".tres"))
	assert_gt(files.size(), 0, "no unit definitions found")
	for file: String in files:
		var def: UnitDef = load(UNITS_DIR + file)
		assert_not_null(def, file)
		var r := rules.unit_types.get_type(def)
		assert_true(r.is_ok(), "%s: %s" % [file, r.errors])
		if r.is_ok():
			assert_eq(String((r.value as UnitType).id) + ".tres", file, "file name must match the unit id")


func test_demo_scenario_builds() -> void:
	var r := BattleFactory.from_scenario(load("res://data/scenarios/demo_sandbox.tres"), RulesData.load_default(), 1)
	assert_true(r.is_ok(), str(r.errors))
