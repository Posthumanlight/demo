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


## §4.3: 10 Troopers (attack 6, armor penetration 5, passive "+25 % attack vs [Infantry]") vs 8 Guards
## (hp 12, defence 20, [Infantry]). The bonus is a real conditional passive.
func _worked_example(guards_are_infantry: bool = true) -> BattleState:
	var bonus := StatModifierDef.create(StatIds.ATTACK, K.PERCENT, 25,
		TagCondition.create(ConditionContext.TARGET, TagQuery.create([&"infantry"])))
	var guard_tags: Array[StringName] = []
	if guards_are_infantry:
		guard_tags.append(&"infantry")
	return BattleBuilder.new().map([".."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK: 6, StatIds.ARMOR_PENETRATION: 5}).count(10) \
		.with_ability(AbilityDef.create(&"anti_infantry_drill", [bonus])) \
		.unit(2, Vector2i(1, 0), 1, 5, UnitDef.MODE_GROUND, guard_tags) \
		.with_stats({StatIds.HP: 12, StatIds.DEFENCE: 20}).count(8).build()


func test_worked_example_bonus_needs_the_infantry_tag() -> void:
	var b := DamageCalculator.compute(_request(_worked_example(false)), false)
	assert_eq(b.base, 60, "no [Infantry] on the target: no +25 %")
	assert_eq(b.trace.from_source(&"ability:anti_infantry_drill").size(), 0)


func test_worked_example_trace() -> void:
	var b := DamageCalculator.compute(_request(_worked_example()), false)
	var steps: Array[StringName] = []
	for e in b.trace.entries:
		steps.append(e.step)
	var expected: Array[StringName] = [&"base", &"percent", &"defence", &"taken"]
	assert_eq(steps, expected, "pipeline order")
	var bonus := b.trace.from_source(&"ability:anti_infantry_drill")
	assert_eq(bonus.size(), 1)
	assert_eq([bonus[0].step, bonus[0].stat, bonus[0].value, bonus[0].before, bonus[0].after],
		[&"percent", StatIds.ATTACK, 25, 60, 75])
	var defence := b.trace.entries[2]
	assert_eq([defence.value, defence.before, defence.after], [15, 75, 65])


func _amount_against_defence(defence: int) -> int:
	var state := _duel({StatIds.ATTACK: 100}, 10, {StatIds.DEFENCE: defence}, 1)
	return DamageCalculator.compute(_request(state), false).amount


func test_worked_example_without_crit() -> void:
	var b := DamageCalculator.compute(_request(_worked_example()), false)
	assert_eq(b.base, 75, "60 base +25 %")
	assert_false(b.critical)
	assert_eq(b.after_crit, 75)
	assert_eq(b.effective_defence, 15)
	assert_eq(b.after_defence, 65)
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


func test_defence_table() -> void:
	# 1000 damage: K = 100, so the multiplier is 100 / (100 + D), rounded down.
	assert_eq(_amount_against_defence(0), 1000)
	assert_eq(_amount_against_defence(10), 909)
	assert_eq(_amount_against_defence(25), 800)
	assert_eq(_amount_against_defence(50), 666)
	assert_eq(_amount_against_defence(100), 500)
	assert_eq(_amount_against_defence(200), 333)
	assert_eq(_amount_against_defence(300), 250)


func test_armor_penetration_never_takes_defence_below_zero() -> void:
	var state := _duel({StatIds.ATTACK: 10, StatIds.ARMOR_PENETRATION: 50}, 1, {StatIds.DEFENCE: 20}, 1)
	var b := DamageCalculator.compute(_request(state), false)
	assert_eq(b.effective_defence, 0)
	assert_eq(b.amount, 10)


func test_ignores_defence_skips_the_defence_step() -> void:
	var state := _duel({StatIds.ATTACK: 10}, 3, {StatIds.DEFENCE: 100}, 1)
	var r := _request(state)
	r.ignores_defence = true
	var b := DamageCalculator.compute(r, false)
	assert_eq(b.effective_defence, 0)
	assert_eq(b.amount, 30)


func test_damage_taken_scales_the_damage() -> void:
	var state := _duel({StatIds.ATTACK: 10}, 3, {StatIds.DAMAGE_TAKEN: 50}, 1)
	assert_eq(DamageCalculator.compute(_request(state), false).amount, 15)


func test_immunity_deals_no_damage_and_skips_the_minimum() -> void:
	var state := _duel({StatIds.ATTACK: 10}, 3, {StatIds.DAMAGE_TAKEN: 0}, 1)
	assert_eq(DamageCalculator.compute(_request(state), false).amount, 0)


func test_minimum_damage_is_one() -> void:
	var state := _duel({StatIds.ATTACK: 1}, 1, {StatIds.DEFENCE: 1000000}, 1)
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


# --- Anti-Infantry (abilities.md §7.1, shipped on the gunship) ---

const ANTI_INFANTRY := preload("res://data/abilities/anti_infantry.tres")


func _gunship_vs(target_tags: Array, target_defence: int) -> BattleState:
	var tags: Array[StringName] = []
	tags.assign(target_tags)
	return BattleBuilder.new().map([".."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK: 9}).count(2).with_ability(ANTI_INFANTRY) \
		.unit(2, Vector2i(1, 0), 1, 5, UnitDef.MODE_GROUND, tags) \
		.with_stats({StatIds.HP: 10, StatIds.DEFENCE: target_defence}).count(10).build()


func test_anti_infantry_doubles_damage_against_infantry() -> void:
	# 2 gunships x attack 9 = 18, +100 % vs [Infantry] = 36; defence 2: floor(36 * 100 / 102) = 35.
	var b := DamageCalculator.compute(_request(_gunship_vs([&"infantry", &"human"], 2)), false)
	assert_eq(b.base, 36)
	assert_eq(b.amount, 35)
	var bonus := b.trace.from_source(&"ability:anti_infantry")
	assert_eq(bonus.size(), 1)
	assert_eq([bonus[0].step, bonus[0].value, bonus[0].before, bonus[0].after], [&"percent", 100, 18, 36])


func test_anti_infantry_does_nothing_against_vehicles() -> void:
	# 18, defence 8: floor(18 * 100 / 108) = 16.
	var b := DamageCalculator.compute(_request(_gunship_vs([&"walker"], 8)), false)
	assert_eq(b.base, 18)
	assert_eq(b.amount, 16)
	assert_eq(b.trace.from_source(&"ability:anti_infantry").size(), 0)


func test_trace_survives_the_damage_event_round_trip() -> void:
	var state := _gunship_vs([&"infantry"], 2)
	var events := services.damage.deal(state, _request(state))
	var dealt := events[0] as DamageDealtEvent
	assert_eq(dealt.trace.size(), 4, "base, percent, defence, taken")
	var decoded: DamageDealtEvent = BattleEventCodec.create_default() \
		.decode(JSON.parse_string(JSON.stringify(dealt.to_dict()))).value
	assert_eq(decoded.trace.to_array(), dealt.trace.to_array())
	assert_eq(decoded.trace.from_source(&"ability:anti_infantry")[0].after, 36)

func test_flat_amount_skips_stack_scaling_but_not_defence() -> void:
	var state := _duel({StatIds.ATTACK: 50}, 10, {StatIds.DEFENCE: 2}, 5)
	var request := DamageRequest.from_formula(state.unit(1), state.unit(2), 20, null)
	var b := DamageCalculator.compute(request, false)
	assert_eq(b.base, 20, "no attack, no stack count")
	assert_eq(b.amount, 19, "floor(20 * 100 / 102)")


func test_flat_amount_still_applies_percent() -> void:
	var state := _duel({}, 10, {StatIds.DEFENCE: 0}, 5)
	var request := DamageRequest.from_formula(state.unit(1), state.unit(2), 20, null)
	request.percent = 50
	assert_eq(DamageCalculator.compute(request, false).base, 10)


func test_commander_source_has_no_crit_and_no_penetration() -> void:
	var state := BattleBuilder.new().map([".."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(1, 0)).commander(1).build()
	var request := DamageRequest.from_formula(state.commander_of(1), state.unit(2), 10, null)
	assert_eq(DamageCalculator.crit_chance(request), 0)
	assert_gt(DamageCalculator.compute(request, false).amount, 0)


func test_non_flat_request_from_a_commander_is_a_programming_error() -> void:
	var state := BattleBuilder.new().map([".."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(1, 0)).commander(1).build()
	var request := DamageRequest.new(state.commander_of(1), state.unit(2))
	var b := DamageCalculator.compute(request, false)
	assert_eq(b.base, 0)
	assert_push_error("non-flat damage needs a unit source")
