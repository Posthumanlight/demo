extends GutTest
## Passive abilities installed at unit construction (docs/design/abilities.md §7.1), including the shipped
## Anti-Infantry.

const K := StatModifier.Kind
const ANTI_INFANTRY := preload("res://data/abilities/anti_infantry.tres")
const LINE_SHOT := preload("res://data/abilities/line_shot.tres")


func _rules() -> RulesData:
	return RulesData.load_default()


func _unit(def: UnitDef, count: int = 1, id: int = 1) -> BattleUnit:
	var rules := _rules()
	var type: UnitType = rules.unit_types.get_type(def).value
	return BattleUnit.create(id, type, 1, Vector2i.ZERO, count, rules.stats, rules.tags)


func _ctx(holder: BattleUnit, target: Object) -> ConditionContext:
	return ConditionContext.new(holder, holder, target)


## No shipped unit has these two abilities now.
func _gunner() -> BattleUnit:
	var def := UnitDef.create(&"gunner", {StatIds.ATTACK: 9, &"max_energy": 20})
	def.abilities = [ANTI_INFANTRY, LINE_SHOT]
	return _unit(def)


func test_a_unit_gets_its_types_abilities() -> void:
	var gunner := _gunner()
	assert_eq(gunner.type.abilities, [ANTI_INFANTRY, LINE_SHOT] as Array[AbilityDef])
	assert_eq(gunner.stats.modifiers_of(StatIds.ATTACK)[0].source, &"ability:anti_infantry")


func test_anti_infantry_is_conditional_on_the_target() -> void:
	var gunner := _gunner()
	var infantry := _unit(TestContent.unit_def(&"magi_noviate"), 1, 2)
	var cavalry := _unit(TestContent.unit_def(&"katafractes"), 1, 3)
	assert_eq(gunner.stats.value(StatIds.ATTACK), 9, "no target: the conditional bonus doesn't count")
	assert_eq(gunner.stats.value_in(StatIds.ATTACK, _ctx(gunner, infantry)), 18, "+100 % vs [Infantry]")
	assert_eq(gunner.stats.value_in(StatIds.ATTACK, _ctx(gunner, cavalry)), 9, "no bonus vs cavalry")


func test_inherited_infantry_tag_counts() -> void:
	var gunner := _gunner()
	var upgraded := _unit(TestContent.unit_def(&"magi_synesis"), 1, 2)
	assert_eq(gunner.stats.value_in(StatIds.ATTACK, _ctx(gunner, upgraded)), 18)


func test_unconditional_passive_sets_starting_hp() -> void:
	var tough := AbilityDef.create(&"tough", [StatModifierDef.create(StatIds.HP, K.ADD, 5)])
	var def := UnitDef.create(&"grunt", {StatIds.HP: 10})
	def.abilities = [tough]
	var unit := _unit(def, 3)
	assert_eq(unit.stats.value(StatIds.HP), 15)
	assert_eq(unit.health.top_hp, 15)
	assert_eq(unit.health.total(15), 45)


func test_granted_tags_are_visible() -> void:
	var granted: Array[StringName] = [&"veteran"]
	var drilled := AbilityDef.create(&"drilled", [], granted)
	var def := UnitDef.create(&"grunt")
	def.abilities = [drilled]
	var unit := _unit(def)
	assert_true(unit.has_tag(&"veteran"))
	assert_false(unit.type.has_tag(&"veteran"), "granted at runtime, not part of the type")


func test_shipped_anti_infantry_validates() -> void:
	var rules := _rules()
	assert_eq(ANTI_INFANTRY.validate(rules.stats, rules.tags), PackedStringArray())
	assert_eq(ANTI_INFANTRY.source_id(), &"ability:anti_infantry")
