extends GutTest
## A commander in battle (docs/design/commanders-in-battle.md): a BattleActor built from a CommanderType,
## its own passives installed before its pools, and speed read from its own stat catalog.

var rules: RulesData


func before_each() -> void:
	rules = RulesData.load_default()


func _commander(def: CommanderDef, id: int = 100, side: int = 1) -> BattleCommander:
	var result := rules.commander_types.get_type(def)
	assert_true(result.is_ok(), str(result.errors))
	return BattleCommander.create(id, result.value, side, rules.commander_stats, rules.tags)


func test_commander_starts_with_full_tactics_points() -> void:
	var commander := _commander(load("res://data/commanders/field_commander.tres"))
	assert_eq(commander.stats.value(CommanderStatIds.MAX_TACTICS_POINTS), 10)
	assert_eq(commander.tactics_points().current, 10)
	assert_true(commander.is_commander())
	assert_eq(commander.display_name(), "Field Commander")


func test_own_passives_apply_before_pools() -> void:
	var commander := _commander(load("res://data/commanders/tactician.tres"))
	assert_eq(commander.stats.value(CommanderStatIds.MAX_TACTICS_POINTS), 15)
	assert_eq(commander.tactics_points().current, 15, "the pool starts full at the modified maximum")
	assert_eq(commander.stats.modifiers_of(&"max_tactics_points")[0].source, &"ability:tactical_reserves")


func test_speed_and_tags() -> void:
	var type_tags: Array[StringName] = [&"human"]
	var def := CommanderDef.create(&"tagged", {&"speed": 9}, type_tags)
	var commander := _commander(def, 101, 2)
	assert_eq(commander.speed(), 9)
	assert_eq(commander.speed(), commander.stats.value(CommanderStatIds.SPEED))
	assert_eq(commander.id, 101)
	assert_eq(commander.side, 2)
	assert_true(commander.has_tag(&"human"), "type tag")
	assert_false(commander.has_tag(&"veteran"))
	var granted: Array[StringName] = [&"veteran"]
	commander.tags.grant(&"test", granted)
	assert_true(commander.has_tag(&"veteran"), "runtime grant")


func test_unit_speed_is_its_speed_stat() -> void:
	var type: UnitType = rules.unit_types.get_type(load("res://data/units/trooper.tres")).value
	var unit := BattleUnit.create(1, type, 1, Vector2i.ZERO, 5, rules.stats, rules.tags)
	assert_eq(unit.speed(), unit.stats.value(StatIds.SPEED))
	assert_false(unit.is_commander())
	assert_eq(unit.actor_type(), type)
