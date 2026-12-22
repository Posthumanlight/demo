extends GutTest
## The whole generator: repeatable maps, retries, fairness and failures (strategic-map-generation.md §4, §6).

var _rules := AdventureRules.load_default()
var _generator := WorldGenerator.new(_rules)
var _duel := WorldGenFixtures.shipped(&"border_duel", _rules)


func _generate(template: WorldTemplate, seed_value: int) -> GeneratedWorld:
	var result := _generator.generate(WorldGenRequest.create(template, seed_value))
	assert_eq(result.errors, PackedStringArray())
	return result.value


func _hash(world: GeneratedWorld) -> String:
	return AdventureMapCodec.content_hash(world.map)


## The shipped rules with other tuning numbers.
func _rules_with(tuning: Dictionary) -> AdventureRules:
	var content := AdventureContent.load_from(AdventureRules.ROOT)
	content.tuning = content.tuning.duplicate()
	for field: String in tuning:
		content.tuning.set(field, tuning[field])
	return AdventureRules.create(content).value


func test_same_request_same_map() -> void:
	var first := _generate(_duel, 1)
	assert_eq(_hash(_generate(_duel, 1)), _hash(first))
	assert_ne(_hash(_generate(_duel, 2)), _hash(first))
	assert_eq(first.map.name, "Border Duel")
	assert_eq([first.map.template_id, first.map.seed, first.map.generator_version],
			[&"border_duel", 1, WorldGenerator.GENERATOR_VERSION])


func test_extreme_seeds() -> void:
	for seed_value: int in [0, -1, 9223372036854775807]:
		var world := _generate(_duel, seed_value)
		assert_eq(world.map.seed, seed_value)
		assert_eq(AdventureMapValidator.validate(world.map, _rules), PackedStringArray())


func test_unrealisable_template_fails_with_a_reason() -> void:
	var template := WorldGenFixtures.template([Vector2i(5, 5), Vector2i(95, 95), Vector2i(50, 50), Vector2i(95, 5),
			Vector2i(5, 95)], [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 3), Vector2i(2, 4)])
	var result := _generator.generate(WorldGenRequest.create(template, 1))
	assert_false(result.is_ok())
	assert_eq(result.errors[0], "no map in 8 attempts; the last one failed: "
			+ "regions 'r0' and 'r1' are connected but don't touch")


func test_best_attempt_is_kept_when_none_is_fair() -> void:
	var strict := _rules_with({"travel_tolerance_pct": 0, "tiles_tolerance_pct": 0, "max_attempts": 3})
	var world: GeneratedWorld = WorldGenerator.new(strict).generate(WorldGenRequest.create(_duel, 1)).value
	assert_false(world.metrics.within_tolerance)
	assert_eq(world.metrics.attempts, 3)
	assert_eq(AdventureMapValidator.validate(world.map, _rules), PackedStringArray())
	assert_eq(world.metrics.rejections.size(), 3, "every attempt says what was wrong with it")
	var kept := world.metrics.worst_excess(strict.tuning)
	assert_gt(kept, 0)
	for attempt in 3:
		var ctx := WorldGenFixtures.run(_duel, 1, strict, WorldGenerator.default_steps(), attempt)
		if ctx.failure.is_empty():
			var other := WorldMeasurer.measure(WorldGenerator.build_map(ctx, 1, attempt), strict)
			assert_lte(kept, other.worst_excess(strict.tuning), "attempt %d" % attempt)


func test_the_first_fair_attempt_wins() -> void:
	var lax := _rules_with({"travel_tolerance_pct": 100, "tiles_tolerance_pct": 100, "value_tolerance_pct": 100})
	var world: GeneratedWorld = WorldGenerator.new(lax).generate(WorldGenRequest.create(_duel, 1)).value
	assert_true(world.metrics.within_tolerance)
	assert_eq(world.metrics.rejections.size(), world.map.attempt, "every earlier attempt was rejected for a reason")


func test_a_failing_check_rejects_the_attempt() -> void:
	var generator := WorldGenerator.new(_rules_with({"max_attempts": 2}))
	generator.register_check(NeverHappy.new())
	var result := generator.generate(WorldGenRequest.create(_duel, 1))
	assert_eq(result.errors, PackedStringArray(["no map in 2 attempts; the last one failed: too boring"]))


func test_broken_template_is_refused_before_generating() -> void:
	var template := WorldGenFixtures.shipped(&"border_duel", _rules)
	template.regions[1].theme = &"moon"
	assert_eq(_generator.generate(WorldGenRequest.create(template, 1)).errors,
			PackedStringArray(["region 'middle': unknown theme 'moon'"]))


func test_metrics_of_a_generated_map() -> void:
	var metrics := _generate(_duel, 1).metrics
	assert_eq(metrics.starts.size(), 2)
	for start: Dictionary in metrics.starts:
		for figure in WorldMetrics.FIGURES:
			assert_gt(start[figure], 0, figure)
	assert_eq(metrics.starts[0][&"value"], metrics.starts[1][&"value"], "start regions get the same objects")
	assert_eq(metrics.spreads[&"value"], 0)
	assert_eq(metrics.spreads.size(), WorldMetrics.FIGURES.size())


class NeverHappy extends WorldCheck:
	func problems(_map: AdventureMapDef, _metrics: WorldMetrics, _template: WorldTemplate,
			_rules: AdventureRules) -> PackedStringArray:
		return PackedStringArray(["too boring"])


func test_a_cancelled_request_stops() -> void:
	var request := WorldGenRequest.create(_duel, 1)
	request.cancel()
	assert_eq(_generator.generate(request).errors, PackedStringArray(["cancelled"]))
