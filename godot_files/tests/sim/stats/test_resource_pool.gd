extends GutTest
## Resource pools (docs/design/units-and-stats.md §5).

const K := StatModifier.Kind

var stats: StatBlock
var pool: ResourcePool


func before_each() -> void:
	stats = StatFixtures.block({StatIds.MAX_ENERGY: 20, StatIds.ENERGY_REGEN: 5})
	pool = ResourcePool.new(PoolDef.create(&"energy", StatIds.MAX_ENERGY, StatIds.ENERGY_REGEN, true), stats)


func test_starts_full() -> void:
	assert_eq(pool.current, 20)


func test_starts_empty_when_configured() -> void:
	var empty := ResourcePool.new(PoolDef.create(&"rage", StatIds.MAX_ENERGY, &"", false), stats)
	assert_eq(empty.current, 0)


func test_spend() -> void:
	assert_true(pool.spend(15))
	assert_eq(pool.current, 5)
	assert_false(pool.can_spend(6))
	assert_false(pool.spend(6))
	assert_eq(pool.current, 5)


func test_gain_is_capped() -> void:
	pool.spend(10)
	assert_eq(pool.gain(50, stats), 10)
	assert_eq(pool.current, 20)


func test_regen_uses_regen_stat() -> void:
	pool.spend(12)
	assert_eq(pool.regen(stats), 5)
	assert_eq(pool.current, 13)


func test_max_decrease_clamps_current() -> void:
	pool.on_max_changed(20, 8)
	assert_eq(pool.current, 8)


func test_max_increase_leaves_current() -> void:
	pool.spend(5)
	pool.on_max_changed(20, 30)
	assert_eq(pool.current, 15)


func test_unit_pools_creates_every_catalog_pool() -> void:
	var pools := ActorPools.new(stats.registry(), stats)
	assert_not_null(pools.pool(&"energy"))
	assert_eq(pools.pool(&"energy").current, 20)
	assert_null(pools.pool(&"nope"))
	assert_eq(pools.capped_by(StatIds.MAX_ENERGY).size(), 1)
