extends GutTest

var reg: StatRegistry


func before_each() -> void:
	reg = StatFixtures.registry()


func test_index_lookup() -> void:
	assert_true(reg.has(StatIds.ATTACK))
	assert_eq(reg.def_at(reg.index_of(StatIds.ATTACK)).id, StatIds.ATTACK)
	assert_eq(reg.index_of(&"nope"), -1)


func test_build_base_uses_defaults() -> void:
	var base := reg.build_base({})
	assert_eq(base.size(), reg.size())
	assert_eq(base[reg.index_of(StatIds.HP)], 1)
	assert_eq(base[reg.index_of(StatIds.CRIT_MULTIPLIER)], 150)


func test_build_base_applies_overrides() -> void:
	var base := reg.build_base({StatIds.ATTACK: 7})
	assert_eq(base[reg.index_of(StatIds.ATTACK)], 7)


func test_default_from_follows_the_source_base_value() -> void:
	var base := reg.build_base({StatIds.SIZE: 3})
	assert_eq(base[reg.index_of(StatFixtures.SIZE_ECHO)], 3)


func test_explicit_value_beats_default_from() -> void:
	var base := reg.build_base({StatIds.SIZE: 3, StatFixtures.SIZE_ECHO: 1})
	assert_eq(base[reg.index_of(StatFixtures.SIZE_ECHO)], 1)


func test_build_base_clamps() -> void:
	var base := reg.build_base({StatIds.CRIT_CHANCE: 250})
	assert_eq(base[reg.index_of(StatIds.CRIT_CHANCE)], 100)


func test_invalid_catalog_fails_to_build() -> void:
	var c := StatFixtures.catalog()
	c.stats.append(StatDef.create(StatIds.HP))
	assert_false(StatRegistry.create(c).is_ok())
