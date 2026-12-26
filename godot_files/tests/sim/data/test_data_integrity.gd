extends GutTest
## Every shipped data file is valid against the shipped stat and tag catalogs.

const UNITS_DIR := "res://data/units/"
const ABILITIES_DIR := "res://data/abilities/"
const COMMANDERS_DIR := "res://data/commanders/"
const OBJECTIVES_DIR := "res://data/objectives/"
const MAPGEN_PRESETS_DIR := "res://data/mapgen/presets/"
const MAPGEN_BIOMES_DIR := "res://data/mapgen/biomes/"
const MAPGEN_STAMPS_DIR := "res://data/mapgen/stamps/"


func test_every_unit_definition_compiles() -> void:
	var rules := RulesData.load_default()
	assert_not_null(rules)
	var paths := ContentIndex.files(UNITS_DIR)
	assert_gt(paths.size(), 0, "no unit definitions found")
	for path in paths:
		var def: UnitDef = load(path)
		assert_not_null(def, path)
		var r := rules.unit_types.get_type(def)
		assert_true(r.is_ok(), "%s: %s" % [path, r.errors])
		if r.is_ok():
			assert_eq(String((r.value as UnitType).id) + ".tres", path.get_file(), "file name must match the unit id")


## Units live in family folders: data/units/<faction>/<family>/<id>.tres. A family is a base unit and its
## upgrades: the folder name without its tier prefix (`t2_`) is the base's id, the base has no parent, and
## every other unit in the folder descends from it (units-and-stats.md, Unit families).
func test_unit_files_follow_family_layout() -> void:
	var tier_prefix := RegEx.create_from_string("^t\\d+_")
	for path in ContentIndex.files(UNITS_DIR):
		var parts := path.trim_prefix(UNITS_DIR).split("/")
		assert_eq(parts.size(), 3, "%s: expected <faction>/<family>/<id>.tres" % path)
		if parts.size() != 3:
			continue
		var family_dir := UNITS_DIR + parts[0] + "/" + parts[1] + "/"
		var base_id := tier_prefix.sub(parts[1], "")
		var base_path := family_dir + base_id + ".tres"
		assert_true(ResourceLoader.exists(base_path), "%s: family base %s is missing" % [path, base_path])
		if not ResourceLoader.exists(base_path):
			continue
		var base: UnitDef = load(base_path)
		assert_null(base.parent, "%s: a family base has no parent" % base_path)
		var def: UnitDef = load(path)
		var ancestor: ActorDef = def
		while ancestor != null and ancestor.id != base.id:
			ancestor = ancestor.parent
		assert_not_null(ancestor, "%s: must descend from its family base '%s'" % [path, base.id])


## A shipped unit type as a stack on a battle (3x3 board, so the titan fits).
func _unit(id: StringName) -> BattleUnit:
	var state := BattleBuilder.new().map(["...", "...", "..."]) \
		.typed_unit(TestContent.unit_def(id), 1, Vector2i(0, 0)).build()
	return state.unit(1)


func test_titan_ignores_zoc_and_is_towering() -> void:
	var titan := _unit(&"titan")
	assert_true(titan.has_tag(&"ignores_zoc"))
	assert_true(titan.has_tag(&"towering"))
	assert_true(titan.has_tag(SightTags.IGNORES_LINE_OF_SIGHT))
	assert_true(titan.has_tag(SightTags.ALWAYS_VISIBLE))


func test_gunship_flies() -> void:
	assert_eq(_unit(&"gunship").movement_mode(), UnitDef.MODE_FLYING)


func test_veteran_inherits_from_trooper() -> void:
	var veteran := _unit(&"veteran_trooper")
	var trooper := _unit(&"trooper")
	assert_gt(veteran.stats.value(StatIds.ATTACK), trooper.stats.value(StatIds.ATTACK), "overridden")
	assert_eq(veteran.stats.value(StatIds.DEFENCE), trooper.stats.value(StatIds.DEFENCE), "inherited")
	assert_true(veteran.has_tag(&"infantry"), "inherited tag")
	assert_true(veteran.has_tag(&"veteran"), "added tag")


## Placeholder stats (docs/factions/empire.md): a little above the Noviate's; the rest is inherited.
func test_magi_synesis_upgrades_the_noviate() -> void:
	var units: Dictionary = ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value
	assert_true(units.has(&"magi_synesis"), "no unit file")
	if not units.has(&"magi_synesis"):
		return
	assert_eq((load(units[&"magi_synesis"]) as UnitDef).parent.id, &"magi_noviate")
	var synesis := _unit(&"magi_synesis")
	var noviate := _unit(&"magi_noviate")
	assert_false(BasicAttack.profile_for(synesis).is_melee, "a ranged caster, like her base")
	assert_true(synesis.has_tag(&"infantry") and synesis.has_tag(&"human"))
	for stat: StringName in [StatIds.HP, StatIds.ATTACK, StatIds.DEFENCE]:
		assert_gt(synesis.stats.value(stat), noviate.stats.value(stat), String(stat))
	for stat: StringName in [StatIds.ATTACK_RANGE, StatIds.MOVEMENT, StatIds.SPEED]:
		assert_eq(synesis.stats.value(stat), noviate.stats.value(stat), String(stat))


func test_every_commander_definition_compiles() -> void:
	var rules := RulesData.load_default()
	assert_not_null(rules)
	var paths := ContentIndex.files(COMMANDERS_DIR)
	assert_gt(paths.size(), 0, "no commander definitions found")
	for path in paths:
		var def: CommanderDef = load(path)
		assert_not_null(def, path)
		var r := rules.commander_types.get_type(def)
		assert_true(r.is_ok(), "%s: %s" % [path, r.errors])
		if r.is_ok():
			assert_eq(String((r.value as CommanderType).id) + ".tres", path.get_file(),
				"file name must match the commander id")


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
	var gunship := rules.unit_types.get_type(TestContent.unit_def(&"gunship"))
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


func test_every_mapgen_preset_validates() -> void:
	var files := _tres_files(MAPGEN_PRESETS_DIR)
	assert_eq(files, ["chokepoints.tres", "flanks.tres", "open.tres"], "the shipped presets")
	for file: String in files:
		var preset: MapGenPreset = load(MAPGEN_PRESETS_DIR + file)
		assert_not_null(preset, file)
		assert_eq(preset.validate(), PackedStringArray(), file)
		assert_eq(String(preset.id) + ".tres", file, "file name must match the preset id")
		assert_eq(preset.size_classes, [MapSizeClass.SMALL, MapSizeClass.MEDIUM, MapSizeClass.LARGE], file)
		for feature in preset.features:
			assert_true(feature.stamp.resource_path.begins_with(MAPGEN_STAMPS_DIR),
					"%s: stamps are referenced, not embedded" % file)


func test_every_mapgen_biome_validates() -> void:
	var files := _tres_files(MAPGEN_BIOMES_DIR)
	assert_eq(files, ["plains.tres"], "the shipped biomes")
	for file: String in files:
		var biome: MapGenBiome = load(MAPGEN_BIOMES_DIR + file)
		assert_not_null(biome, file)
		assert_eq(biome.validate(), PackedStringArray(), file)
		assert_eq(String(biome.id) + ".tres", file, "file name must match the biome id")
		for role in [TerrainRole.OPEN, TerrainRole.ROUGH, TerrainRole.LOW_OBSTACLE, TerrainRole.HIGH_OBSTACLE,
				TerrainRole.WATER]:
			var terrain := biome.terrain_for(role)
			assert_not_null(terrain, "%s: role %d" % [file, role])
			if terrain != null:
				assert_true(terrain.resource_path.begins_with("res://data/terrain/"),
						"%s: role %d uses a shipped terrain" % [file, role])
				assert_eq(terrain.validate(), PackedStringArray(), file)


func test_every_mapgen_stamp_validates() -> void:
	var files := _tres_files(MAPGEN_STAMPS_DIR)
	assert_eq(files, ["bunker_line.tres", "crater_ring.tres", "ruined_chapel.tres"], "the shipped stamps")
	for file: String in files:
		var stamp: MapGenStamp = load(MAPGEN_STAMPS_DIR + file)
		assert_not_null(stamp, file)
		assert_eq(stamp.validate(), PackedStringArray(), file)
		assert_eq(String(stamp.id) + ".tres", file, "file name must match the stamp id")


func _tres_files(dir: String) -> Array:
	var files := Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool: return f.ends_with(".tres"))
	files.sort()
	return files


func test_katafractes_is_2x2_melee_cavalry() -> void:
	var units: Dictionary = ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value
	assert_true(units.has(&"katafractes"), "no unit file")
	if not units.has(&"katafractes"):
		return
	var unit := _unit(&"katafractes")
	assert_eq(unit.size(), 2)
	assert_true(BasicAttack.profile_for(unit).is_melee)
	assert_true(unit.has_tag(&"cavalry") and unit.has_tag(&"human"))
	assert_false(unit.has_tag(&"infantry"), "mounted")
	assert_true(unit.type.abilities.is_empty(), "no abilities yet")
