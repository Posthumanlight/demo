extends GutTest
## The single entry point for changing unit stats (docs/design/units-and-stats.md §3, §1, §5).

const K := StatModifier.Kind

var state: BattleState
var unit: BattleUnit
var service: StatChangeService


func before_each() -> void:
	state = BattleBuilder.new().map(["..."]).unit(1, Vector2i(0, 0)) \
		.with_stats({StatIds.HP: 12, StatIds.ATTACK: 6, StatIds.MAX_ENERGY: 20}).count(8).build()
	unit = state.unit(1)
	service = BattleServices.create_default().stat_changes


func _def(stat: StringName, kind: StatModifier.Kind, value: int) -> StatModifierDef:
	return StatModifierDef.create(stat, kind, value)


func _stats_event(events: Array[BattleEvent]) -> UnitStatsChangedEvent:
	for e in events:
		if e is UnitStatsChangedEvent:
			return e
	return null


func _health_event(events: Array[BattleEvent]) -> UnitHealthChangedEvent:
	for e in events:
		if e is UnitHealthChangedEvent:
			return e
	return null


func test_new_modifier_gets_increasing_order() -> void:
	var a := service.new_modifier(state, _def(StatIds.ATTACK, K.ADD, 1), &"a")
	var b := service.new_modifier(state, _def(StatIds.ATTACK, K.ADD, 1), &"b")
	assert_gt(b.order, a.order)


func test_adding_a_modifier_reports_old_and_new_values() -> void:
	var mod := service.new_modifier(state, _def(StatIds.ATTACK, K.PERCENT, 50), &"bless")
	var events := service.add_modifier(unit, mod)
	assert_eq(unit.stats.value(StatIds.ATTACK), 9)
	var e := _stats_event(events)
	assert_not_null(e)
	assert_eq(e.unit_id, 1)
	assert_eq(e.stats, [StatIds.ATTACK])
	assert_eq(e.old_values, PackedInt32Array([6]))
	assert_eq(e.new_values, PackedInt32Array([9]))
	assert_null(_health_event(events), "attack doesn't touch health")


func test_modifier_with_no_visible_effect_emits_nothing() -> void:
	var mod := service.new_modifier(state, _def(StatIds.ATTACK, K.ADD, 0), &"noop")
	assert_eq(service.add_modifier(unit, mod).size(), 0)


func test_max_hp_increase_shifts_health_and_emits_health_event() -> void:
	unit.health.take_damage(57, 12)  # 4 left, top 3
	var mod := service.new_modifier(state, _def(StatIds.HP, K.ADD, 5), &"devour")
	var events := service.add_modifier(unit, mod)
	assert_eq(unit.health.top_hp, 8)
	var h := _health_event(events)
	assert_not_null(h)
	assert_eq(h.count, 4)
	assert_eq(h.top_hp, 8)


func test_removing_max_hp_buff_never_kills() -> void:
	var mod := service.new_modifier(state, _def(StatIds.HP, K.ADD, 5), &"buff")
	service.add_modifier(unit, mod)
	unit.health.take_damage(15, 17)  # 8 x 17 = 136 -> 121: 8 creatures, top 2
	service.remove_modifier(unit, mod)
	assert_eq(unit.health.count, 8)
	assert_eq(unit.health.top_hp, 1)


func test_lowering_max_energy_clamps_the_pool() -> void:
	var energy := unit.pools.pool(&"energy")
	assert_eq(energy.current, 20)
	service.add_modifier(unit, service.new_modifier(state, _def(StatIds.MAX_ENERGY, K.ADD, -15), &"drain"))
	assert_eq(energy.current, 5)


func test_remove_by_source_only_removes_that_source() -> void:
	service.add_modifiers(unit, [
		service.new_modifier(state, _def(StatIds.ATTACK, K.ADD, 2), &"bless"),
		service.new_modifier(state, _def(StatIds.HP, K.ADD, 3), &"bless"),
		service.new_modifier(state, _def(StatIds.ATTACK, K.ADD, 1), &"banner"),
	])
	var events := service.remove_by_source(unit, &"bless")
	assert_eq(unit.stats.value(StatIds.ATTACK), 7)
	assert_eq(unit.stats.value(StatIds.HP), 12)
	assert_eq(_stats_event(events).stats.size(), 2)


func test_registered_handler_runs_on_change() -> void:
	var seen: Array = []
	service.register_handler(StatIds.SPEED, func(u: BattleUnit, old_value: int, new_value: int) -> void: seen.append([u.id, old_value, new_value]))
	service.add_modifier(unit, service.new_modifier(state, _def(StatIds.SPEED, K.ADD, 2), &"haste"))
	assert_eq(seen, [[1, 0, 2]])


func test_stats_event_round_trips_through_json() -> void:
	var events := service.add_modifier(unit, service.new_modifier(state, _def(StatIds.ATTACK, K.ADD, 1), &"x"))
	var d: Dictionary = JSON.parse_string(JSON.stringify(_stats_event(events).to_dict()))
	var back := UnitStatsChangedEvent.from_dict(d)
	assert_eq(back.unit_id, 1)
	assert_eq(back.stats, [StatIds.ATTACK])
	assert_eq(back.new_values, PackedInt32Array([7]))


func test_works_with_a_battle_using_a_different_catalog_order() -> void:
	# A catalog in reverse order: every stat index differs from the shipped catalog's.
	var catalog := StatFixtures.catalog()
	catalog.stats.reverse()
	var rules: RulesData = RulesData.from_catalog(catalog).value
	var custom := BattleBuilder.new().with_rules(rules).map(["..."]).unit(1, Vector2i(0, 0)) \
		.with_stats({StatIds.HP: 12, StatIds.MAX_ENERGY: 20}).count(3).build()
	var u := custom.unit(1)
	var shipped_service := BattleServices.create_default().stat_changes  # built with the shipped rules

	var events := shipped_service.add_modifier(u,
		shipped_service.new_modifier(custom, _def(StatIds.MOVEMENT, K.ADD, 2), &"haste"))
	assert_eq(u.stats.value(StatIds.MOVEMENT), 7)
	assert_eq(_stats_event(events).stats, [StatIds.MOVEMENT])
	assert_null(_health_event(events), "a movement change must not run the HP handler")
	assert_eq(u.health.top_hp, 12)

	shipped_service.add_modifier(u, shipped_service.new_modifier(custom, _def(StatIds.MAX_ENERGY, K.ADD, -15), &"drain"))
	assert_eq(u.pools.pool(&"energy").current, 5, "pool clamp follows the unit's own catalog")


func test_modifier_def_validation() -> void:
	var reg := unit.stats.registry()
	assert_eq(_def(StatIds.ATTACK, K.ADD, 1).validate(reg).size(), 0)
	assert_gt(_def(&"nope", K.ADD, 1).validate(reg).size(), 0)
	assert_gt(_def(StatIds.SIZE, K.ADD, 1).validate(reg).size(), 0, "size is not modifiable")
