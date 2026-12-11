extends GutTest
## The `tags(role, query)` condition (docs/design/conditions-and-events.md §2).


func _tag_set(tags: Array) -> TagSet:
	var typed: Array[StringName] = []
	typed.assign(tags)
	return TagSet.new(typed)


func _cond(role: StringName, all: Array) -> TagCondition:
	var typed: Array[StringName] = []
	typed.assign(all)
	return TagCondition.create(role, TagQuery.create(typed))


func test_checks_the_target_role() -> void:
	var ctx := ConditionContext.new(_tag_set([]), _tag_set([]), _tag_set([&"infantry"]))
	assert_true(_cond(ConditionContext.TARGET, [&"infantry"]).is_met(ctx))
	assert_false(_cond(ConditionContext.SOURCE, [&"infantry"]).is_met(ctx))


func test_checks_the_ability_role() -> void:
	var ctx := ConditionContext.new(null, null, null, _tag_set([&"attack", &"melee"]))
	assert_true(_cond(ConditionContext.ABILITY, [&"melee"]).is_met(ctx))
	assert_false(_cond(ConditionContext.ABILITY, [&"ranged"]).is_met(ctx))


func test_missing_role_is_false() -> void:
	assert_false(_cond(ConditionContext.TARGET, []).is_met(ConditionContext.new()))
	assert_false(_cond(ConditionContext.TARGET, []).is_met(null))


func test_viewed_by_keeps_the_interaction() -> void:
	var ctx := ConditionContext.new(_tag_set([&"a"]), _tag_set([&"b"]), _tag_set([&"c"]))
	var other := ConditionContext.viewed_by(ctx, _tag_set([&"d"]))
	assert_true(_cond(ConditionContext.SELF, [&"d"]).is_met(other))
	assert_true(_cond(ConditionContext.TARGET, [&"c"]).is_met(other))


func test_validation() -> void:
	var tags := TagFixtures.registry()
	var stats := StatFixtures.registry()
	assert_eq(_cond(ConditionContext.TARGET, [&"infantry"]).validate(tags, stats), PackedStringArray())
	assert_string_contains("\n".join(_cond(ConditionContext.TARGET, [&"dragon"]).validate(tags, stats)), "dragon")
	assert_string_contains("\n".join(_cond(&"bystander", []).validate(tags, stats)), "unknown role")
