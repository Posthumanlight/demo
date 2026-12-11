extends GutTest


func test_fixture_catalog_is_valid() -> void:
	assert_eq(StatFixtures.catalog().validate(), PackedStringArray())


func test_shipped_catalog_is_valid() -> void:
	var catalog: StatCatalog = load(RulesData.DEFAULT_CATALOG)
	assert_eq(catalog.validate(), PackedStringArray())


func test_duplicate_ids_are_rejected() -> void:
	var c := StatFixtures.catalog()
	c.stats.append(StatDef.create(StatIds.ATTACK))
	assert_true(_has_error(c, "duplicate"))


func test_min_above_max_is_rejected() -> void:
	assert_gt(StatDef.create(&"x", 0, 10, 5).validate().size(), 0)


func test_default_outside_range_is_rejected() -> void:
	assert_gt(StatDef.create(&"x", 50, 0, 10).validate().size(), 0)


func test_missing_required_stat_is_rejected() -> void:
	var c := StatFixtures.catalog()
	for i in c.stats.size():
		if c.stats[i].id == StatIds.MOVEMENT:
			c.stats.remove_at(i)
			break
	assert_true(_has_error(c, "movement"))


func test_unknown_default_from_is_rejected() -> void:
	var c := StatFixtures.catalog()
	c.stats.append(StatDef.create(&"x", 0, 0, 10, true, &"nope"))
	assert_true(_has_error(c, "nope"))


func test_default_from_cycle_is_rejected() -> void:
	var c := StatFixtures.catalog()
	c.stats.append(StatDef.create(&"a", 0, 0, 10, true, &"b"))
	c.stats.append(StatDef.create(&"b", 0, 0, 10, true, &"a"))
	assert_true(_has_error(c, "cycle"))


func test_pool_with_unknown_stat_is_rejected() -> void:
	var c := StatFixtures.catalog()
	c.pools.append(PoolDef.create(&"rage", &"max_rage"))
	assert_true(_has_error(c, "max_rage"))


func test_catalog_checks_the_required_ids_it_is_given() -> void:
	var c := StatCatalog.create([StatDef.create(&"attack")])
	assert_string_contains("\n".join(c.validate(CommanderStatIds.REQUIRED)), "required stat 'magic' is missing")
	assert_eq(c.validate([]), PackedStringArray())
	var created := StatRegistry.create(c, [])
	assert_true(created.is_ok())
	assert_false(StatRegistry.create(c).is_ok(), "the default still requires the unit stats")


func test_missing_required_pool_is_reported() -> void:
	var c := StatCatalog.create([StatDef.create(&"max_tactics_points")])
	var errors := c.validate([], CommanderStatIds.REQUIRED_POOLS)
	assert_string_contains("\n".join(errors), "required pool 'tactics_points' is missing")
	var with_pool := StatCatalog.create(
		[StatDef.create(&"max_tactics_points")], [PoolDef.create(&"tactics_points", &"max_tactics_points")])
	assert_eq(with_pool.validate([], CommanderStatIds.REQUIRED_POOLS), PackedStringArray())


func test_commander_catalog_is_valid_and_has_the_commander_stats() -> void:
	var rules := RulesData.load_default()
	for id in CommanderStatIds.REQUIRED:
		assert_true(rules.commander_stats.has(id), String(id))
	assert_eq(rules.commander_stats.def_of(CommanderStatIds.SPEED).max_value, 100)
	var pools := rules.commander_stats.pools()
	assert_eq(pools.size(), 1)
	assert_eq(pools[0].id, CommanderStatIds.TACTICS_POINTS)
	assert_eq(pools[0].max_stat, CommanderStatIds.MAX_TACTICS_POINTS)
	assert_true(pools[0].start_full)
	assert_eq(pools[0].regen_stat, &"")


func _has_error(c: StatCatalog, needle: String) -> bool:
	for e in c.validate():
		if e.contains(needle):
			return true
	return false
