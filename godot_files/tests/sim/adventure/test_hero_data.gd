extends GutTest
## Heroes and the start of a match as data (docs/strategic design/heroes.md §2, §4).

var _rules := AdventureRules.load_default()


func _hero(id: StringName, movement := 60, commander: CommanderDef = null) -> HeroDef:
	var hero := HeroDef.new()
	hero.id = id
	hero.display_name = "Test"
	hero.movement = movement
	hero.commander = commander if commander != null else CommanderDef.create(&"test_commander")
	return hero


func _start(heroes: Array[StringName], resources: Dictionary[StringName, int]) -> MatchStartDef:
	var start := MatchStartDef.new()
	start.heroes = heroes
	start.resources = resources
	return start


func test_shipped_heroes() -> void:
	assert_eq(_rules.hero_ids(), [&"aurelia", &"cassian", &"leontius", &"theodora"] as Array[StringName])
	var commanders := RulesData.load_default().commander_types
	for id in _rules.hero_ids():
		var hero := _rules.hero(id)
		assert_eq(hero.movement, 60, id)
		assert_eq(hero.faction, &"f0_empire", id)
		assert_ne(hero.display_name, "", id)
		assert_true(commanders.get_type(hero.commander).is_ok(), id)
	assert_null(_rules.hero(&"nobody"))


func test_hero_problems_are_reported() -> void:
	assert_eq(_hero(&"ok").validate(), PackedStringArray())
	assert_eq(_hero(&"").validate(), PackedStringArray(["a hero has an empty id"]))
	assert_eq(_hero(&"slow", 0).validate(), PackedStringArray(["hero 'slow': movement must be >= 1"]))
	var alone := _hero(&"alone")
	alone.commander = null
	assert_eq(alone.validate(), PackedStringArray(["hero 'alone': no commander"]))


func test_match_start_names_known_content() -> void:
	var content := AdventureContent.load_from(AdventureRules.ROOT)
	content.match_start = _start([&"aurelia", &"ghost"], {&"gold": -1, &"mana": 5})
	assert_eq(AdventureRules.create(content).errors, PackedStringArray([
		"match start: unknown hero 'ghost'",
		"match start: the amount of gold must be >= 0",
		"match start: unknown resource 'mana'",
	]))
	content.match_start = _start([], {})
	assert_eq(AdventureRules.create(content).errors, PackedStringArray(["match start: no heroes"]))
	content.match_start = null
	assert_eq(AdventureRules.create(content).errors, PackedStringArray(["no match start"]))


func test_shipped_match_start() -> void:
	assert_eq(_rules.match_start.resources, {&"gold": 2000, &"metals": 10, &"materials": 10, &"food": 50,
			&"manpower": 50} as Dictionary[StringName, int])


func test_hero_for_repeats() -> void:
	var start := _start([&"a", &"b", &"c", &"d"], {})
	assert_eq([start.hero_for(1), start.hero_for(4), start.hero_for(5)], [&"a", &"d", &"a"])
