class_name WorldGenerator
extends RefCounted
## Makes an adventure map from a template and a seed (strategic-map-generation.md §4, §6). Each attempt runs the steps on
## a fresh context, builds the map, checks it and compares the start regions. The first correct and fair map wins;
## otherwise the fairest correct one; without a correct one the request fails with the last reason.
##
## Stateless between calls. New steps and checks are one class each.

## Bump when the same request gives another map (the golden maps in test_world_sweep.gd show it).
const GENERATOR_VERSION := 1

var _rules: AdventureRules
var _steps: Array[WorldGenStep] = default_steps()
var _checks: Array[WorldCheck] = [StructureCheck.new(), SizeCheck.new(), CrossingCheck.new(), ContentCheck.new()]


func _init(rules: AdventureRules) -> void:
	_rules = rules


static func default_steps() -> Array[WorldGenStep]:
	return [LayoutStep.new(), RegionStep.new(), TerritoryStep.new(), BorderStep.new(), NodeStep.new(), RoadStep.new(),
			ObstacleStep.new(), TerrainStep.new(), ObjectStep.new(), GuardStep.new()]


func set_steps(steps: Array[WorldGenStep]) -> void:
	_steps = steps


func register_check(check: WorldCheck) -> void:
	_checks.append(check)


## SimResult with a GeneratedWorld.
func generate(request: WorldGenRequest) -> SimResult:
	var errors := request.template.validate(_rules)
	if not errors.is_empty():
		return SimResult.fail(errors)
	var best: GeneratedWorld = null
	var rejections := PackedStringArray()
	var attempts := 0
	var last_reason := ""
	while attempts < _rules.tuning.max_attempts and (best == null or not best.metrics.within_tolerance):
		var result := _attempt(request, attempts)
		if request.is_cancelled:
			return SimResult.fail(PackedStringArray(["cancelled"]))
		attempts += 1
		if not result.is_ok():
			last_reason = "; ".join(result.errors)
			rejections.append(last_reason)
			continue
		var world: GeneratedWorld = result.value
		if not world.metrics.within_tolerance:
			rejections.append("not fair enough: %s" % world.metrics.excess_text(_rules.tuning))
		if best == null or world.metrics.worst_excess(_rules.tuning) < best.metrics.worst_excess(_rules.tuning):
			best = world
	if best == null:
		return SimResult.fail(PackedStringArray([
			"no map in %d attempts; the last one failed: %s" % [attempts, last_reason]]))
	best.metrics.attempts = attempts
	best.metrics.rejections = rejections
	return SimResult.ok(best)


## SimResult with the attempt's GeneratedWorld, or why there is none.
func _attempt(request: WorldGenRequest, attempt: int) -> SimResult:
	var ctx := WorldGenContext.new(request, _rules, attempt)
	for step in _steps:
		if request.is_cancelled:
			ctx.fail("cancelled")
		else:
			step.run(ctx)
		if not ctx.failure.is_empty():
			return SimResult.fail(PackedStringArray([ctx.failure]))
	var map := build_map(ctx, request.seed, attempt)
	var metrics := WorldMeasurer.measure(map, _rules)
	for check in _checks:
		var problems := check.problems(map, metrics, request.template, _rules)
		if not problems.is_empty():
			return SimResult.fail(problems)
	return SimResult.ok(GeneratedWorld.create(map, metrics))


## The finished map of a context after all steps.
static func build_map(ctx: WorldGenContext, seed_value: int, attempt: int) -> AdventureMapDef:
	var map := AdventureMapDef.new()
	map.name = ctx.template.name
	map.size = ctx.size
	map.terrain_ids = ctx.terrain_ids
	map.terrain = ctx.terrain
	map.territory = ctx.territory_of
	for plan in ctx.region_plans:
		var region := AdventureRegion.new()
		region.id = StringName(plan.spec.id)
		region.name = plan.spec.name
		region.theme = plan.spec.theme
		region.content = plan.spec.content
		region.guard_level = plan.spec.guard
		region.start_slot = plan.spec.start
		map.regions.append(region)
	for plan in ctx.territory_plans:
		var territory := AdventureTerritory.new()
		territory.region = plan.region
		territory.node_id = plan.node.id
		map.territories.append(territory)
	map.links = ctx.links
	map.objects = ctx.objects
	map.guards = ctx.guards
	map.template_id = ctx.template.id
	map.seed = seed_value
	map.generator_version = GENERATOR_VERSION
	map.attempt = attempt
	return map
