extends GutTest
## The modifier pipeline of docs/design/units-and-stats.md §3.1.

const K := StatModifier.Kind

var def := StatDef.create(&"x", 0, 0, 1000)


func _mod(kind: StatModifier.Kind, value: int, order: int = 0) -> StatModifier:
	return StatModifier.new(0, kind, value, &"test", order)


func _eval(base: int, mods: Array[StatModifier], d: StatDef = def) -> int:
	return StatCalculator.evaluate(base, mods, d)


func test_no_modifiers_returns_base() -> void:
	assert_eq(_eval(10, []), 10)


func test_adds_then_summed_percent() -> void:
	# (10 + 2) * (100 + 50 - 25) / 100 = 15
	assert_eq(_eval(10, [_mod(K.ADD, 2), _mod(K.PERCENT, 50), _mod(K.PERCENT, -25)]), 15)


func test_percent_floors() -> void:
	assert_eq(_eval(3, [_mod(K.PERCENT, 25)]), 3)  # 3.75 -> 3
	assert_eq(_eval(7, [_mod(K.PERCENT, 50)]), 10)  # 10.5 -> 10


func test_multipliers_apply_in_order_each_floored() -> void:
	# 15 * 50% = 7 (7.5 floored), then * 150% = 10 (10.5 floored)
	assert_eq(_eval(15, [_mod(K.MULTIPLY, 50, 1), _mod(K.MULTIPLY, 150, 2)]), 10)


func test_multiply_comes_after_percent() -> void:
	# (10 * 200%) = 20, then * 50% = 10   (not 10 * 50% * ... in another order)
	assert_eq(_eval(10, [_mod(K.MULTIPLY, 50, 1), _mod(K.PERCENT, 100, 2)]), 10)


func test_last_set_wins_and_overrides_everything_before() -> void:
	var mods: Array[StatModifier] = [_mod(K.ADD, 5, 1), _mod(K.SET, 3, 2), _mod(K.SET, 8, 3), _mod(K.PERCENT, 100, 4)]
	assert_eq(_eval(10, mods), 8)


func test_result_is_clamped() -> void:
	var small := StatDef.create(&"c", 0, 0, 100)
	assert_eq(_eval(90, [_mod(K.ADD, 50)], small), 100)
	assert_eq(_eval(10, [_mod(K.ADD, -50)], small), 0)


func test_negative_values_floor_toward_minus_infinity() -> void:
	var signed := StatDef.create(&"s", 0, -1000, 1000)
	assert_eq(_eval(-7, [_mod(K.PERCENT, -50)], signed), -4)  # -3.5 -> -4


func test_non_modifiable_ignores_modifiers() -> void:
	var fixed := StatDef.create(&"size", 1, 1, 3, false)
	assert_eq(_eval(2, [_mod(K.ADD, 1), _mod(K.SET, 3)], fixed), 2)


func test_scaled_multiplies_by_count_before_percent() -> void:
	# docs/design/attacks-and-damage.md §4.3: attack 6 x 10 creatures, +25% -> 75
	assert_eq(StatCalculator.evaluate_scaled(6, 10, [_mod(K.PERCENT, 25)], def), 75)


func test_scaled_includes_flat_bonus_per_creature() -> void:
	# (6 + 1) * 10 = 70
	assert_eq(StatCalculator.evaluate_scaled(6, 10, [_mod(K.ADD, 1)], def), 70)


func test_scaled_set_overrides_the_per_creature_value() -> void:
	assert_eq(StatCalculator.evaluate_scaled(6, 10, [_mod(K.SET, 2)], def), 20)
