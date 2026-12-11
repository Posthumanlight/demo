extends GutTest

const K := StatModifier.Kind


class StubCondition extends Condition:
	var answer: bool

	func _init(p_answer: bool) -> void:
		answer = p_answer

	func is_met(_context: ConditionContext) -> bool:
		return answer


var block: StatBlock
var reg: StatRegistry


func before_each() -> void:
	block = StatFixtures.block({StatIds.ATTACK: 10, StatIds.DEFENSE: 4})
	reg = block.registry()


func _mod(stat: StringName, kind: StatModifier.Kind, value: int, source: StringName = &"s", order: int = 0,
		condition: Condition = null) -> StatModifier:
	return StatModifier.new(reg.index_of(stat), kind, value, source, order, condition)


func test_reads_base_and_defaults() -> void:
	assert_eq(block.value(StatIds.ATTACK), 10)
	assert_eq(block.base(StatIds.ATTACK), 10)
	assert_eq(block.value(StatIds.CRIT_MULTIPLIER), 150)


func test_value_at_matches_value() -> void:
	assert_eq(block.value_at(reg.index_of(StatIds.DEFENSE)), 4)


func test_add_modifier_changes_value_but_not_base() -> void:
	assert_true(block.add_modifier(_mod(StatIds.ATTACK, K.PERCENT, 50)))
	assert_eq(block.value(StatIds.ATTACK), 15)
	assert_eq(block.base(StatIds.ATTACK), 10)


func test_cache_is_invalidated_on_change() -> void:
	assert_eq(block.value(StatIds.ATTACK), 10)
	var m := _mod(StatIds.ATTACK, K.ADD, 3)
	block.add_modifier(m)
	assert_eq(block.value(StatIds.ATTACK), 13)
	assert_true(block.remove_modifier(m))
	assert_eq(block.value(StatIds.ATTACK), 10)


func test_remove_unknown_modifier_returns_false() -> void:
	assert_false(block.remove_modifier(_mod(StatIds.ATTACK, K.ADD, 3)))


func test_remove_by_source_removes_only_that_source() -> void:
	block.add_modifier(_mod(StatIds.ATTACK, K.ADD, 3, &"bless"))
	block.add_modifier(_mod(StatIds.DEFENSE, K.ADD, 2, &"bless"))
	block.add_modifier(_mod(StatIds.ATTACK, K.ADD, 1, &"banner"))
	var touched := block.remove_by_source(&"bless")
	assert_eq(touched.size(), 2)
	assert_eq(block.value(StatIds.ATTACK), 11)
	assert_eq(block.value(StatIds.DEFENSE), 4)


func test_non_modifiable_stat_rejects_modifiers() -> void:
	assert_false(block.add_modifier(_mod(StatIds.SIZE, K.ADD, 1)))
	assert_eq(block.value(StatIds.SIZE), 1)


func test_multipliers_follow_order_not_insertion() -> void:
	block.add_modifier(_mod(StatIds.ATTACK, K.SET, 50, &"a", 2))
	block.add_modifier(_mod(StatIds.ATTACK, K.SET, 20, &"b", 1))
	assert_eq(block.value(StatIds.ATTACK), 50, "the set with the higher order wins")


func test_conditional_modifier_only_counts_in_value_in() -> void:
	block.add_modifier(_mod(StatIds.ATTACK, K.PERCENT, 25, &"vs_cavalry", 0, StubCondition.new(true)))
	block.add_modifier(_mod(StatIds.ATTACK, K.PERCENT, 100, &"never", 0, StubCondition.new(false)))
	assert_eq(block.value(StatIds.ATTACK), 10, "unconditional view ignores conditional modifiers")
	assert_eq(block.value_in(StatIds.ATTACK, ConditionContext.new()), 12)


func test_scaled_value() -> void:
	block.add_modifier(_mod(StatIds.ATTACK, K.PERCENT, 25))
	assert_eq(block.scaled_value(StatIds.ATTACK, 10), 125)


func test_modifiers_of_returns_a_copy_in_order() -> void:
	block.add_modifier(_mod(StatIds.ATTACK, K.ADD, 1, &"b", 5))
	block.add_modifier(_mod(StatIds.ATTACK, K.ADD, 2, &"a", 3))
	var mods := block.modifiers_of(StatIds.ATTACK)
	assert_eq(mods.size(), 2)
	assert_eq(mods[0].order, 3)
	mods.clear()
	assert_eq(block.modifiers_of(StatIds.ATTACK).size(), 2)
