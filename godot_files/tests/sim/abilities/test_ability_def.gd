extends GutTest
## Active ability data and its validation (docs/design/abilities.md §3–6). Evaluation of the blocks is tested
## in the later ability test files.

const R := TargetFilter.Relation


func _rules() -> RulesData:
	return RulesData.load_default()


func _gunship_shot() -> AbilityDef:
	var ops: Array[AbilityOperation] = [AbilityFixtures.attack_damage(75)]
	var costs: Array[AbilityCost] = [AbilityFixtures.pool_cost(&"energy", 15), AbilityFixtures.cooldown(2)]
	var targeting := AbilityFixtures.cell_targeting(AbilityFixtures.line(6))
	return AbilityFixtures.active(&"line_shot", targeting, ops, costs, true, true)


func _has_error(errors: PackedStringArray, text: String) -> bool:
	for e in errors:
		if e.contains(text):
			return true
	return false


func test_active_ability_with_targeting_and_operation_validates() -> void:
	var rules := _rules()
	var strike := AbilityFixtures.strike()
	assert_true(strike.is_active())
	assert_eq(strike.validate(rules.commander_stats, rules.tags), PackedStringArray())
	assert_eq(_gunship_shot().validate(rules.stats, rules.tags), PackedStringArray())


func test_passive_is_not_active() -> void:
	assert_false(AbilityDef.create(&"tough").is_active())


func test_active_ability_without_targeting_is_rejected() -> void:
	var ops: Array[AbilityOperation] = [AbilityFixtures.deal_damage(AbilityFixtures.formula(5))]
	var ability := AbilityFixtures.active(&"x", null, ops)
	var rules := _rules()
	assert_eq(ability.validate(rules.stats, rules.tags),
		PackedStringArray(["ability 'x': active ability needs targeting"]))


func test_active_ability_without_operations_is_rejected() -> void:
	var ability := AbilityFixtures.active(&"x", AbilityFixtures.unit_targeting(R.HOSTILE), [])
	var rules := _rules()
	assert_eq(ability.validate(rules.stats, rules.tags),
		PackedStringArray(["ability 'x': active ability needs at least one operation"]))


func test_unknown_term_stat_is_rejected_when_the_unit_compiles() -> void:
	var def := UnitDef.create(&"grunt")
	def.abilities = [AbilityFixtures.strike()]
	var r := _rules().unit_types.get_type(def)
	assert_false(r.is_ok(), "units have no 'magic' stat")
	assert_true(_has_error(r.errors, "unit 'grunt': ability 'strike': amount term reads unknown stat 'magic'"),
		str(r.errors))


func test_strike_compiles_on_a_commander() -> void:
	var def := CommanderDef.create(&"caster")
	def.abilities = [AbilityFixtures.strike()]
	var r := _rules().commander_types.get_type(def)
	assert_true(r.is_ok(), str(r.errors))


func test_line_shape_width_2_is_rejected() -> void:
	var ops: Array[AbilityOperation] = [AbilityFixtures.attack_damage(75)]
	var ability := AbilityFixtures.active(&"wide", AbilityFixtures.cell_targeting(AbilityFixtures.line(6, 2)), ops)
	var rules := _rules()
	assert_eq(ability.validate(rules.stats, rules.tags),
		PackedStringArray(["ability 'wide': line width 2 is not supported (only width 1)"]))


func test_trigger_kind_is_still_rejected() -> void:
	var ability := AbilityFixtures.strike()
	ability.kind = AbilityDef.Kind.TRIGGER
	var rules := _rules()
	assert_true(_has_error(ability.validate(rules.commander_stats, rules.tags),
		"ability 'strike': only passive and active abilities are supported so far"))


func test_shape_and_cost_bounds() -> void:
	var rules := _rules()
	var ops: Array[AbilityOperation] = [AbilityFixtures.deal_damage(AbilityFixtures.formula(5))]
	var costs: Array[AbilityCost] = [AbilityFixtures.pool_cost(&"energy", 0), AbilityFixtures.cooldown(0)]
	var ability := AbilityFixtures.active(&"x", AbilityFixtures.cell_targeting(AbilityFixtures.square(0)), ops, costs)
	var errors := ability.validate(rules.stats, rules.tags)
	assert_true(_has_error(errors, "ability 'x': square size must be at least 1"), str(errors))
	assert_true(_has_error(errors, "ability 'x': pool cost amount must be at least 1"), str(errors))
	assert_true(_has_error(errors, "ability 'x': cooldown must be at least 1 turn"), str(errors))
	assert_eq(errors.size(), 3, str(errors))


func test_own_pool_is_checked_against_the_holder_catalog() -> void:
	var rules := _rules()
	var ability := _gunship_shot()
	assert_eq(ability.validate(rules.stats, rules.tags), PackedStringArray(), "units have energy")
	assert_true(_has_error(ability.validate(rules.commander_stats, rules.tags),
		"ability 'line_shot': pool cost uses unknown pool 'energy'"))


func test_side_pool_is_checked_against_the_commander_catalog() -> void:
	var rules := _rules()
	var strike := AbilityFixtures.strike()
	assert_eq(strike.validate_side_pools(rules.commander_stats), PackedStringArray())
	(strike.costs[0] as PoolCost).pool = &"mana"
	assert_eq(strike.validate_side_pools(rules.commander_stats),
		PackedStringArray(["ability 'strike': side pool cost uses unknown pool 'mana'"]))
	assert_eq(_gunship_shot().validate_side_pools(rules.commander_stats), PackedStringArray(),
		"own pools aren't side pools")


func test_unknown_filter_tag_is_rejected() -> void:
	var targeting := AbilityFixtures.unit_targeting(R.HOSTILE)
	targeting.filter.query = TagQuery.create([&"no_such_tag"])
	var ops: Array[AbilityOperation] = [AbilityFixtures.deal_damage(AbilityFixtures.formula(5))]
	var rules := _rules()
	assert_true(_has_error(AbilityFixtures.active(&"x", targeting, ops).validate(rules.stats, rules.tags),
		"ability 'x': tag query uses unknown tag 'no_such_tag'"))


func test_missing_blocks_are_rejected() -> void:
	var rules := _rules()
	var targeting := AbilityFixtures.unit_targeting(R.HOSTILE)
	targeting.filter = null
	var op := DealDamageOperation.new()
	var ops: Array[AbilityOperation] = [op, null]
	var errors := AbilityFixtures.active(&"x", targeting, ops).validate(rules.stats, rules.tags)
	assert_true(_has_error(errors, "ability 'x': unit targeting needs a filter"), str(errors))
	assert_true(_has_error(errors, "ability 'x': deal_damage needs an amount"), str(errors))
	assert_true(_has_error(errors, "ability 'x': null operation"), str(errors))


func test_resurrect_and_extra_turn_validate() -> void:
	var rules := _rules()
	var resurrect := ResurrectOperation.new()
	resurrect.amount = AbilityFixtures.formula(20, [AbilityFixtures.term(CommanderStatIds.MAGIC, 1000)])
	var ops: Array[AbilityOperation] = [resurrect, GrantExtraTurnOperation.new()]
	var ability := AbilityFixtures.active(&"x", AbilityFixtures.unit_targeting(R.OWN_SIDE, -1, false, true), ops)
	assert_eq(ability.validate(rules.commander_stats, rules.tags), PackedStringArray())
	resurrect.amount = null
	assert_true(_has_error(ability.validate(rules.commander_stats, rules.tags),
		"ability 'x': resurrect needs an amount"))


func test_resurrect_must_add_hp() -> void:
	var rules := _rules()
	var resurrect := ResurrectOperation.new()
	resurrect.amount = AbilityFixtures.formula(0, [AbilityFixtures.term(CommanderStatIds.MAGIC, 1000)])
	var ops: Array[AbilityOperation] = [resurrect]
	var ability := AbilityFixtures.active(&"x", AbilityFixtures.unit_targeting(R.OWN_SIDE, -1, false, true), ops)
	var errors := ability.validate(rules.commander_stats, rules.tags)
	assert_true(_has_error(errors, "ability 'x': resurrect flat amount must be at least 1"), str(errors))
	resurrect.amount = AbilityFixtures.formula(5, [AbilityFixtures.term(CommanderStatIds.MAGIC, -100)])
	errors = ability.validate(rules.commander_stats, rules.tags)
	assert_true(_has_error(errors, "ability 'x': resurrect term percent must not be negative"), str(errors))


func test_two_costs_on_the_same_pool_and_scope_are_rejected() -> void:
	var rules := _rules()
	var ops: Array[AbilityOperation] = [AbilityFixtures.attack_damage(75)]
	var costs: Array[AbilityCost] = [AbilityFixtures.pool_cost(&"energy", 5), AbilityFixtures.pool_cost(&"energy", 10)]
	var ability := AbilityFixtures.active(&"x", AbilityFixtures.cell_targeting(AbilityFixtures.line(6)), ops, costs)
	var errors := ability.validate(rules.stats, rules.tags)
	assert_true(_has_error(errors, "ability 'x': two costs on pool 'energy' (own)"), str(errors))
	costs = [AbilityFixtures.pool_cost(&"energy", 5),
		AbilityFixtures.pool_cost(CommanderStatIds.TACTICS_POINTS, 5, PoolCost.Scope.SIDE)]
	ability.costs = costs
	assert_eq(ability.validate(rules.stats, rules.tags), PackedStringArray(), "different pools are fine")
