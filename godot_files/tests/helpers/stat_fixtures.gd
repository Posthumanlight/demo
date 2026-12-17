class_name StatFixtures
extends RefCounted
## Small, fully controlled stat catalogs for stat-system unit tests (independent of the tunable
## data/stats/stat_catalog.tres). Contains every StatIds.REQUIRED stat so it validates, plus SIZE_ECHO, a
## test-only stat that defaults from `size` (exercises `default_from`).

const SIZE_ECHO := &"size_echo"


static func catalog() -> StatCatalog:
	var stats: Array[StatDef] = []
	for id in StatIds.REQUIRED:
		stats.append(StatDef.create(id, 0, 0, 1000))
	_replace(stats, StatDef.create(StatIds.HP, 1, 1, 1000))
	_replace(stats, StatDef.create(StatIds.SIZE, 1, 1, 3, false))
	stats.append(StatDef.create(SIZE_ECHO, 0, 0, 10, true, StatIds.SIZE))
	_replace(stats, StatDef.create(StatIds.CRIT_CHANCE, 0, 0, 100))
	_replace(stats, StatDef.create(StatIds.CRIT_MULTIPLIER, 150, 100, 1000))
	_replace(stats, StatDef.create(StatIds.DAMAGE_TAKEN, 100, 0, 1000))
	var pools: Array[PoolDef] = [PoolDef.create(&"energy", StatIds.MAX_ENERGY, StatIds.ENERGY_REGEN, true)]
	return StatCatalog.create(stats, pools)


static func registry() -> StatRegistry:
	var r := StatRegistry.create(catalog())
	assert(r.is_ok(), str(r.errors))
	return r.value


static func block(values: Dictionary = {}) -> StatBlock:
	var reg := registry()
	return StatBlock.new(reg, reg.build_base(values))


static func _replace(stats: Array[StatDef], def: StatDef) -> void:
	for i in stats.size():
		if stats[i].id == def.id:
			stats[i] = def
			return
	stats.append(def)
