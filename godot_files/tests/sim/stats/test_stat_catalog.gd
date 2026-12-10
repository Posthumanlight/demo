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


func _has_error(c: StatCatalog, needle: String) -> bool:
	for e in c.validate():
		if e.contains(needle):
			return true
	return false
