extends GutTest
## Every shipped data file is valid against the shipped stat and tag catalogs.

const UNITS_DIR := "res://data/units/"
const ABILITIES_DIR := "res://data/abilities/"
const COMMANDERS_DIR := "res://data/commanders/"
const OBJECTIVES_DIR := "res://data/objectives/"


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


func test_every_commander_definition_compiles() -> void:
	var rules := RulesData.load_default()
	assert_not_null(rules)
	var files := Array(DirAccess.get_files_at(COMMANDERS_DIR)).filter(func(f: String) -> bool: return f.ends_with(".tres"))
	assert_gt(files.size(), 0, "no commander definitions found")
	for file: String in files:
		var def: CommanderDef = load(COMMANDERS_DIR + file)
		assert_not_null(def, file)
		var r := rules.commander_types.get_type(def)
		assert_true(r.is_ok(), "%s: %s" % [file, r.errors])
		if r.is_ok():
			assert_eq(String((r.value as CommanderType).id) + ".tres", file, "file name must match the commander id")


func test_demo_scenario_builds() -> void:
	var r := BattleFactory.from_scenario(load("res://data/scenarios/demo_sandbox.tres"), RulesData.load_default(), 1)
	assert_true(r.is_ok(), str(r.errors))


func test_every_ability_validates() -> void:
	var rules := RulesData.load_default()
	var files := Array(DirAccess.get_files_at(ABILITIES_DIR)).filter(func(f: String) -> bool: return f.ends_with(".tres"))
	assert_gt(files.size(), 0, "no abilities found")
	for file: String in files:
		var def: AbilityDef = load(ABILITIES_DIR + file)
		assert_not_null(def, file)
		# An ability is valid if it fits units or commanders (the actor compilers check the actual owner).
		var unit_errors := def.validate(rules.stats, rules.tags)
		var commander_errors := def.validate(rules.commander_stats, rules.tags)
		assert_true(unit_errors.is_empty() or commander_errors.is_empty(),
			"%s: units: %s; commanders: %s" % [file, unit_errors, commander_errors])
		# Side pools (Tactics Points) live in the commander catalog whoever holds the ability.
		assert_eq(def.validate_side_pools(rules.commander_stats), PackedStringArray(), file)
		assert_eq(String(def.id) + ".tres", file, "file name must match the ability id")


func test_shipped_tag_catalog_is_valid() -> void:
	assert_eq((load(RulesData.DEFAULT_TAG_CATALOG) as TagCatalog).validate(), PackedStringArray())


func test_shipped_commander_catalog_is_valid() -> void:
	var catalog: StatCatalog = load(RulesData.DEFAULT_COMMANDER_CATALOG)
	assert_not_null(catalog)
	assert_eq(catalog.validate(CommanderStatIds.REQUIRED, CommanderStatIds.REQUIRED_POOLS), PackedStringArray())


func test_shipped_actives_are_wired_to_their_owners() -> void:
	var rules := RulesData.load_default()
	var gunship := rules.unit_types.get_type(load(UNITS_DIR + "gunship.tres"))
	assert_true(gunship.is_ok(), str(gunship.errors))
	var unit_abilities: Array = (gunship.value as UnitType).abilities.map(func(a: AbilityDef) -> StringName: return a.id)
	assert_true(unit_abilities.has(&"line_shot"))
	assert_true(unit_abilities.has(&"anti_infantry"), "the passive is kept")
	for commander_file: String in ["field_commander.tres", "tactician.tres"]:
		var r := rules.commander_types.get_type(load(COMMANDERS_DIR + commander_file))
		assert_true(r.is_ok(), str(r.errors))
		var actives: Array = (r.value as CommanderType).abilities \
			.filter(func(a: AbilityDef) -> bool: return a.kind == AbilityDef.Kind.ACTIVE) \
			.map(func(a: AbilityDef) -> String: return String(a.id))
		actives.sort()
		assert_eq(actives, ["bombard", "rally", "resurrect", "strike"], commander_file)


func test_every_objective_validates() -> void:
	var rules := RulesData.load_default()
	var files := Array(DirAccess.get_files_at(OBJECTIVES_DIR)).filter(func(f: String) -> bool: return f.ends_with(".tres"))
	assert_gt(files.size(), 0, "no objectives found")
	for file: String in files:
		var def: ObjectiveDef = load(OBJECTIVES_DIR + file)
		assert_not_null(def, file)
		assert_eq(def.validate(rules.tags), PackedStringArray(), file)
		assert_eq(String(def.id) + ".tres", file, "file name must match the objective id")
