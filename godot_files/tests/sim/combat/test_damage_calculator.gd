extends GutTest
## The damage pipeline as pure math (docs/design/attacks-and-damage.md §4.2–§4.4).
## Unit 1 (side 1) is the source, unit 2 (side 2) the target.

const K := StatModifier.Kind

var services: BattleServices


func before_each() -> void:
	services = BattleServices.create_default()


func _duel(source_stats: Dictionary, source_count: int, target_stats: Dictionary, target_count: int) -> BattleState:
	return BattleBuilder.new().map([".."]) \
		.unit(1, Vector2i(0, 0)).with_stats(source_stats).count(source_count) \
		.unit(2, Vector2i(1, 0)).with_stats(target_stats).count(target_count).build()


func _request(state: BattleState) -> DamageRequest:
	var source := state.unit(1)
	return DamageRequest.for_attack(source, state.unit(2), BasicAttack.profile_for(source))


func _add_mod(state: BattleState, unit_id: int, stat: StringName, kind: StatModifier.Kind, value: int) -> void:
	var mod := services.stat_changes.new_modifier(state, StatModifierDef.create(stat, kind, value), &"test")
	services.stat_changes.add_modifier(state.unit(unit_id), mod)


## §4.3: 10 Troopers (attack 6, armor penetration 5, +25 % attack) vs 8 Guards (hp 12, defense 20).
## Conditions don't exist yet, so the "+25 % vs [Infantry]" bonus is an unconditional modifier here.
func _worked_example() -> BattleState:
	var state := _duel({StatIds.ATTACK: 6, StatIds.ARMOR_PENETRATION: 5}, 10, {StatIds.HP: 12, StatIds.DEFENSE: 20}, 8)
	_add_mod(state, 1, StatIds.ATTACK, K.PERCENT, 25)
	return state


func _amount_against_defense(defense: int) -> int:
	var state := _duel({StatIds.ATTACK: 100}, 10, {StatIds.DEFENSE: defense}, 1)
	return DamageCalculator.compute(_request(state), false).amount


func test_worked_example_without_crit() -> void:
	var b := DamageCalculator.compute(_request(_worked_example()), false)
	assert_eq(b.base, 75, "60 base +25 %")
	assert_false(b.critical)
	assert_eq(b.after_crit, 75)
	assert_eq(b.effective_defense, 15)
	assert_eq(b.after_defense, 65)
	assert_eq(b.damage_taken, 100)
	assert_eq(b.amount, 65)


func test_worked_example_with_crit() -> void:
	var b := DamageCalculator.compute(_request(_worked_example()), true)
	assert_true(b.critical)
	assert_eq(b.after_crit, 112)
	assert_eq(b.amount, 97)


func test_worked_example_preview_kills() -> void:
	var state := _worked_example()
	var p := DamageCalculator.preview(_request(state))
	assert_eq(p.normal.amount, 65)
	assert_eq(p.kills_normal, 5)
	assert_eq(p.critical.amount, 97)
	assert_eq(p.kills_critical, 8, "97 >= 96 total HP: the whole stack dies")
	assert_eq(p.target_count, 8)


func test_preview_never_changes_the_target() -> void:
	var state := _worked_example()
	DamageCalculator.preview(_request(state))
	assert_eq(state.unit(2).health.count, 8)
	assert_eq(state.unit(2).health.top_hp, 12)
	assert_eq(state.random.draws, 0)


func test_defense_table() -> void:
	# 1000 damage: K = 100, so the multiplier is 100 / (100 + D), rounded down.
	assert_eq(_amount_against_defense(0), 1000)
	assert_eq(_amount_against_defense(10), 909)
	assert_eq(_amount_against_defense(25), 800)
	assert_eq(_amount_against_defense(50), 666)
	assert_eq(_amount_against_defense(100), 500)
	assert_eq(_amount_against_defense(200), 333)
	assert_eq(_amount_against_defense(300), 250)


func test_armor_penetration_never_takes_defense_below_zero() -> void:
	var state := _duel({StatIds.ATTACK: 10, StatIds.ARMOR_PENETRATION: 50}, 1, {StatIds.DEFENSE: 20}, 1)
	var b := DamageCalculator.compute(_request(state), false)
	assert_eq(b.effective_defense, 0)
	assert_eq(b.amount, 10)


func test_ignores_defense_skips_the_defense_step() -> void:
	var state := _duel({StatIds.ATTACK: 10}, 3, {StatIds.DEFENSE: 100}, 1)
	var r := _request(state)
	r.ignores_defense = true
	var b := DamageCalculator.compute(r, false)
	assert_eq(b.effective_defense, 0)
	assert_eq(b.amount, 30)


func test_damage_taken_scales_the_damage() -> void:
	var state := _duel({StatIds.ATTACK: 10}, 3, {StatIds.DAMAGE_TAKEN: 50}, 1)
	assert_eq(DamageCalculator.compute(_request(state), false).amount, 15)


func test_immunity_deals_no_damage_and_skips_the_minimum() -> void:
	var state := _duel({StatIds.ATTACK: 10}, 3, {StatIds.DAMAGE_TAKEN: 0}, 1)
	assert_eq(DamageCalculator.compute(_request(state), false).amount, 0)


func test_minimum_damage_is_one() -> void:
	var state := _duel({StatIds.ATTACK: 1}, 1, {StatIds.DEFENSE: 1000000}, 1)
	var b := DamageCalculator.compute(_request(state), false)
	assert_eq(b.after_taken, 0)
	assert_eq(b.amount, 1)


func test_zero_attack_deals_nothing() -> void:
	var state := _duel({StatIds.ATTACK: 0}, 5, {}, 1)
	assert_eq(DamageCalculator.compute(_request(state), false).amount, 0)


func test_request_percent_scales_the_base() -> void:
	var state := _duel({StatIds.ATTACK: 6}, 10, {}, 1)
	var r := _request(state)
	r.percent = 50
	assert_eq(DamageCalculator.compute(r, false).base, 30)


func test_stack_scaling_comes_before_percentages() -> void:
	# attack 3, +25 %: per creature this would round back to 3; scaled first it gives 37.
	var state := _duel({StatIds.ATTACK: 3}, 10, {}, 1)
	_add_mod(state, 1, StatIds.ATTACK, K.PERCENT, 25)
	assert_eq(DamageCalculator.compute(_request(state), false).base, 37)


func test_crit_multiplier_comes_from_the_source() -> void:
	var state := _duel({StatIds.ATTACK: 10, StatIds.CRIT_MULTIPLIER: 200}, 1, {}, 1)
	assert_eq(DamageCalculator.compute(_request(state), true).amount, 20)


func test_crit_chance_is_clamped() -> void:
	var state := _duel({StatIds.CRIT_CHANCE: 20}, 1, {}, 1)
	assert_eq(DamageCalculator.crit_chance(_request(state)), 20)
	assert_eq(DamageCalculator.preview(_request(state)).crit_chance, 20)
