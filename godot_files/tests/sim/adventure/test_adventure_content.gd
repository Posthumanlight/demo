extends GutTest
## The shipped adventure content (terrain, resources, objects, themes, content profiles, generator tuning) and the
## registry that checks it (items-and-map-sites.md §6, strategic-map-generation.md §5).

const OBJECT_IDS: Array[StringName] = [
	&"city", &"control_node", &"farm", &"gold_mine", &"ironworks", &"market", &"mercenary_camp", &"pile_food",
	&"pile_gold", &"pile_manpower", &"pile_materials", &"pile_metals", &"quarry", &"storehouse", &"training_ground",
	&"treasure_chest", &"village", &"watchtower",
]

var _rules := AdventureRules.load_default()


func _theme(patches: Dictionary[StringName, int], ridge: Dictionary[StringName, int]) -> RegionThemeDef:
	var theme := RegionThemeDef.new()
	theme.id = &"test"
	theme.base = &"grass"
	theme.patches = patches
	theme.ridge = ridge
	return theme


func test_shipped_content_loads() -> void:
	assert_not_null(_rules)
	for folder: String in ["terrain", "resources", "objects", "themes", "contents"]:
		var paths := ContentIndex.files(AdventureRules.ROOT + folder)
		assert_gt(paths.size(), 0, folder)
		for path in paths:
			assert_eq(String(load(path).id) + ".tres", path.get_file(), "file name must match the id")


func test_shipped_objects_match_the_spec() -> void:
	assert_eq(_rules.object_ids(), OBJECT_IDS)
	var mine := _rules.object_def(&"gold_mine")
	assert_eq(mine.size, Vector2i(2, 1))
	assert_eq(mine.entrance, Vector2i(1, 1))
	assert_eq(mine.value, 1500)
	assert_eq(mine.describe(), PackedStringArray(["500 gold per day", "Claim: 1000 gold, 20 manpower"]))
	assert_eq(_rules.object_def(&"storehouse").describe(), PackedStringArray([
		"+25 % income from resource sites in this territory", "Claim: 500 gold, 5 manpower"]))
	assert_eq(_rules.object_def(&"watchtower").describe()[0], "Vision radius 8")
	assert_eq(_rules.object_def(&"market").describe(), PackedStringArray([
			"Trades resources for 50 % of their value"]))
	assert_eq(_rules.object_def(&"pile_food").describe(), PackedStringArray(["Visit: 20 food", "Disappears when taken"]))
	assert_eq(_rules.object_def(&"city").size, Vector2i(5, 5))
	assert_eq(_rules.object_def(&"city").entrance, Vector2i(2, 5))
	assert_eq(_rules.object_def(&"control_node").size, Vector2i(2, 2))


func test_objects_in_a_category_are_sorted() -> void:
	var ids: Array[StringName] = []
	for def in _rules.objects_in(MapObjectDef.Category.SITE):
		ids.append(def.id)
	assert_eq(ids, [&"farm", &"gold_mine", &"ironworks", &"quarry", &"village"] as Array[StringName])


func test_terrain_costs() -> void:
	var costs := {&"road": 1, &"grass": 2, &"sand": 2, &"dirt": 2, &"rough": 3, &"forest": 3, &"snow": 3, &"swamp": 4,
			&"water": 0, &"mountain": 0, &"dense_forest": 0, &"ruins": 0}
	for id: StringName in costs:
		assert_eq(_rules.terrain(id).enter_cost(), costs[id], String(id))


func test_battle_presets_exist() -> void:
	for path in ContentIndex.files(AdventureRules.ROOT + "terrain"):
		var terrain: AdventureTerrainDef = load(path)
		if terrain.passable:
			assert_true(ResourceLoader.exists("res://data/mapgen/presets/%s.tres" % terrain.battle_preset), path)


func test_unknown_ids_give_null() -> void:
	assert_null(_rules.terrain(&"lava"))
	assert_null(_rules.object_def(&"old_mine"))
	assert_null(_rules.theme(&"moon"))
	assert_null(_rules.content(&"none"))
	assert_null(_rules.unit(&"nobody"))
	assert_eq(_rules.unit_power(&"nobody"), 0)


func test_shipped_barriers_match_the_spec() -> void:
	var shares := {
		&"grassland": {&"mountain": 45, &"water": 25, &"dense_forest": 25, &"ruins": 5},
		&"badlands": {&"mountain": 85, &"ruins": 15},
		&"desert": {&"mountain": 70, &"water": 15, &"ruins": 15},
		&"marsh": {&"water": 55, &"dense_forest": 25, &"mountain": 15, &"ruins": 5},
		&"snowfield": {&"mountain": 75, &"dense_forest": 25},
	}
	for id: StringName in shares:
		var ridge := _rules.theme(id).ridge
		assert_eq(ridge.size(), shares[id].size(), String(id))
		for terrain: StringName in shares[id]:
			assert_eq(ridge.get(terrain, 0), shares[id][terrain], "%s: %s" % [id, terrain])


func test_theme_percentages() -> void:
	assert_eq(_theme({&"rough": 60}, {&"mountain": 100}).validate(), PackedStringArray())
	assert_eq(_theme({&"rough": 40, &"forest": 21}, {&"mountain": 100}).validate(), PackedStringArray([
		"theme 'test': patches add up to 61 %, at most 60 % allowed"]))
	assert_eq(_theme({}, {&"mountain": 70}).validate(), PackedStringArray([
		"theme 'test': ridges add up to 70 %, expected 100 %"]))


func test_resources_have_an_order_for_the_player() -> void:
	assert_eq(_rules.resources_in_order().map(func(def: GameResourceDef) -> StringName: return def.id),
			[&"gold", &"metals", &"materials", &"food", &"manpower"])


func test_resources_have_a_value_in_gold() -> void:
	assert_eq(_rules.resource(&"gold").value, 1, "everything is counted in gold")
	assert_false(_rules.resource(&"manpower").tradable)
	assert_eq(SiteFixtures.resource(&"dust", 0).validate(), PackedStringArray(["resource 'dust': the value must be >= 1"]))
	assert_eq(SiteFixtures.resource(&"dust", 1).validate(), PackedStringArray())


func test_registry_reports_bad_references() -> void:
	var content := AdventureContent.load_from(AdventureRules.ROOT)
	content.themes = [_theme({&"mountain": 5}, {&"lava": 100})]
	var node := TerritoryContentDef.new()
	node.required = [&"old_mine"]
	var profile := RegionContentDef.new()
	profile.id = &"test"
	profile.node = node
	content.contents = [profile]
	content.resources.append(content.resources[0])
	assert_eq(AdventureRules.create(content).errors, PackedStringArray([
		"two resources with id 'food'",
		"theme 'test': 'mountain' must be a passable terrain",
		"theme 'test': unknown terrain 'lava'",
		"content 'test': unknown object 'old_mine'",
		"content 'test': no city profile",
	]))


func test_units_and_their_power() -> void:
	var rules := ArmyFixtures.rules({"weak": 8, "mighty": 41})
	assert_eq(rules.unit_ids(), [&"mighty", &"weak"] as Array[StringName])
	assert_eq([rules.unit(&"weak").display_name, rules.unit_power(&"weak"), rules.unit_power(&"mighty")], ["Weak", 8, 41])
	assert_eq(rules.unit_price(&"weak"), 80)
	assert_eq([rules.units_for(&"weak", 150), rules.units_for(&"mighty", 150), rules.units_for(&"mighty", 1)], [19, 4, 1],
			"rounded, at least one")


func test_everything_is_counted_in_gold() -> void:
	var content := SiteFixtures.content()
	content.resources = content.resources.filter(func(def: GameResourceDef) -> bool: return def.id != &"gold")
	assert_has(Array(AdventureRules.create(content).errors), "no resource 'gold'")


func test_unit_problems_are_reported() -> void:
	var content := ArmyFixtures.content({"weak": 8})
	content.units.append(UnitDef.create(&"odd", {&"courage": 3}))
	content.units.append(content.units[0])
	content.units.append(UnitDef.create(&"newcomer", {StatIds.HP: 10}))
	assert_eq(AdventureRules.create(content).errors, PackedStringArray([
		"unit 'odd': unknown stat 'courage'", "two units with id 'weak'",
		"unit power: 'newcomer' has no power (run tools/unit_power.gd)",
		"unit prices: 'newcomer' has no price (run tools/unit_power.gd)"]))
	content = ArmyFixtures.content({"weak": 8})
	content.unit_power_json = "{\"version\": 1, \"power\": {\"weak\": 0}}"
	assert_eq(AdventureRules.create(content).errors,
			PackedStringArray(["unit power: weak: expected an integer from 1 to 100000"]))
	content = ArmyFixtures.content({"weak": 8})
	content.unit_price_json = "{\"version\": 1, \"gold\": {}}"
	assert_eq(AdventureRules.create(content).errors,
			PackedStringArray(["unit prices: 'weak' has no price (run tools/unit_power.gd)"]))
	content.units.clear()
	content.unit_power_json = "{\"version\": 1, \"power\": {}}"
	assert_eq(AdventureRules.create(content).errors, PackedStringArray(["no units"]))


func test_talent_problems_are_reported() -> void:
	var content := SiteFixtures.content()
	content.talents = [
		TalentFixtures.talent(&"odd", [&"ghost"], &"courage", 5),
		TalentFixtures.talent(&"left", [&"right"], HeroStatIds.MOVEMENT, 5),
		TalentFixtures.talent(&"right", [&"left"], HeroStatIds.MOVEMENT, 5),
	]
	content.talents[1].weight = 0
	content.talents[2].modifiers[0].condition = TagCondition.new()
	assert_eq(AdventureRules.create(content).errors, PackedStringArray([
		"talent 'left': the weight must be >= 1",
		"talent 'odd': unknown requirement 'ghost'", "talent 'odd': modifier targets unknown stat 'courage'",
		"talent 'right': conditions only work in battle",
		"talent 'left' can never be learned", "talent 'odd' can never be learned", "talent 'right' can never be learned"]))
	content = SiteFixtures.content()
	content.hero_growth = null
	content.hero_stat_catalog = null
	assert_eq(AdventureRules.create(content).errors, PackedStringArray(["hero stats: no stat catalog", "no hero growth"]))


func test_guard_army_problems_are_reported() -> void:
	var content := ArmyFixtures.content(ArmyFixtures.POWERS, [[1, 1, 100], [8, 1, 0], [2, 0, 0]])
	content.guard_armies.min_count = 0
	assert_eq(AdventureRules.create(content).errors, PackedStringArray([
		"guard armies: counts must be 1 <= min <= max, got 0 and 40",
		"guard armies: an army has 1 to 7 unit types, not 8",
		"guard armies: the weight of 2 types must be >= 1",
		"guard armies: no row for one unit type at any strength"]))
	content.guard_armies = null
	assert_eq(AdventureRules.create(content).errors, PackedStringArray(["no guard armies"]))


func test_tuning_matches_the_spec() -> void:
	var t := _rules.tuning
	assert_eq([t.node_tiles, t.city_tiles, t.open_pct, t.size_step, t.link_pct, t.max_attempts],
			[220, 346, 70, 8, 70, 8])
	assert_eq([t.travel_tolerance_pct, t.tiles_tolerance_pct, t.value_tolerance_pct], [25, 15, 0])
	assert_eq(t.crossing_guard_strength(3), 600)
	assert_eq(t.object_guard_strength(1, 1500), 250)
	assert_eq(t.validate(), PackedStringArray())


func test_map_side_follows_the_land() -> void:
	var region_land := 346 + 4 * 220
	for expected: Vector2i in [Vector2i(3, 72), Vector2i(7, 112), Vector2i(9, 128)]:
		assert_eq(_rules.tuning.map_side(expected.x * region_land), expected.y, "%d regions" % expected.x)
	assert_eq(_rules.tuning.map_side(10), 48, "never below the smallest size")
