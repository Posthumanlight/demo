extends GutTest
## Passive abilities installed at unit construction (docs/design/abilities.md §7.1), including the shipped
## Anti-Infantry on the gunship.

const K := StatModifier.Kind
const ANTI_INFANTRY := preload("res://data/abilities/anti_infantry.tres")


func _rules() -> RulesData:
	return RulesData.load_default()


func _unit(def: UnitDef, count: int = 1, id: int = 1) -> BattleUnit:
	var rules := _rules()
	var type: UnitType = rules.unit_types.get_type(def).value
	return BattleUnit.create(id, type, 1, Vector2i.ZERO, count, rules.stats, rules.tags)


func _ctx(holder: BattleUnit, target: Object) -> ConditionContext:
	return ConditionContext.new(holder, holder, target)


func test_gunship_has_anti_infantry() -> void:
	var gunship := _unit(load("res://data/units/gunship.tres"))
	assert_eq(gunship.type.abilities.size(), 2, "anti_infantry and line_shot")
	assert_eq(gunship.type.abilities[0].id, &"anti_infantry")
	assert_eq(gunship.stats.modifiers_of(StatIds.ATTACK)[0].source, &"ability:anti_infantry")


func test_anti_infantry_is_conditional_on_the_target() -> void:
	var gunship := _unit(load("res://data/units/gunship.tres"))
	var trooper := _unit(load("res://data/units/trooper.tres"), 1, 2)
	var walker := _unit(load("res://data/units/walker.tres"), 1, 3)
	assert_eq(gunship.stats.value(StatIds.ATTACK), 9, "no target: the conditional bonus doesn't count")
	assert_eq(gunship.stats.value_in(StatIds.ATTACK, _ctx(gunship, trooper)), 18, "+100 % vs [Infantry]")
	assert_eq(gunship.stats.value_in(StatIds.ATTACK, _ctx(gunship, walker)), 9, "no bonus vs a walker")


func test_inherited_infantry_tag_counts() -> void:
	var gunship := _unit(load("res://data/units/gunship.tres"))
	var veteran := _unit(load("res://data/units/veteran_trooper.tres"), 1, 2)
	assert_eq(gunship.stats.value_in(StatIds.ATTACK, _ctx(gunship, veteran)), 18)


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
