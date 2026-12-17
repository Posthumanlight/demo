class_name MapGenerator
extends RefCounted
## The random combat map generator (procedural-battle-maps.md §5–§7): steps, measure, checks, repairs, reroll,
## fallback. Stateless between calls: one instance serves every request (BattleServices.mapgen).
##
## For each attempt 0..max_attempts-1, on a fresh MapGenContext (random = MapGenRandom(seed, attempt)):
## 1. run the steps (Frame, Blueprint, Lane, Fill, Feature, Cleanup);
## 2. up to `max_repair_rounds` rounds (ruling): measure; take the issues of the FIRST check (in check order) that
##    has any; none -> success; if one of them asks for `reroll`, the attempt ends; otherwise apply each issue's
##    repair (looked up by its repair id) and record "<check>→<repair>" for each application that changed the
##    map (apply returned true; a repeat answered "no change" is not logged). A round in which no repair changed
##    anything also ends the attempt (measuring the same map again would not help);
## 3. after the last round, measure once more: success only if no check has issues.
## After every attempt failed: the fallback (ruling), the preset's skeleton (Frame, Blueprint, Lane, then
## SkeletonFillStep) on a fresh context with random = MapGenRandom(seed, max_attempts), measured but not checked,
## `used_fallback` set. A generation never fails.
##
## The result: `map` from the canvas and the request's biome; `deploy_zones[slot]` = {"sides": alliance of the
## slot, "cells": the zone} (slot 0 = W); the sites; the metrics of the returned map, with `repairs` (every repair
## of every attempt, in order), `attempts` (attempts run) and `used_fallback`; seed, attempt (the successful
## attempt, max_attempts for the fallback), GENERATOR_VERSION and the preset id.
##
## `generate` expects a request that passed `MapGenRequest.validate()` (callers validate, as they validate
## scenarios); an invalid one is a programming error: push_error and null.
##
## Steps, checks and repairs are injected: the defaults are registered in `_init`, and `set_steps`,
## `set_fallback_steps`, `register_check` and `register_repair` plug in new ones without editing this class.

const GENERATOR_VERSION := 2

var _measurer: MapMeasurer
var _steps: Array[MapGenStep] = []
var _fallback_steps: Array[MapGenStep] = []
var _checks: Array[MapCheck] = []
var _repairs: Dictionary[StringName, MapRepair] = {}


func _init(rules: RulesData, pathfinder: Pathfinder) -> void:
	_measurer = MapMeasurer.new(rules, pathfinder)
	var lanes := LaneStep.new()
	_steps.assign([FrameStep.new(), BlueprintStep.new(), lanes, FillStep.new(), FeatureStep.new(),
			CleanupStep.new()])
	_fallback_steps.assign([FrameStep.new(), BlueprintStep.new(), lanes, SkeletonFillStep.new()])
	_checks = MapChecks.default()
	register_repair(MapIssue.CARVE, CarveRepair.new())
	register_repair(MapIssue.ADD_LANE, AddLaneRepair.new(lanes))
	register_repair(MapIssue.WIDEN, WidenRepair.new())
	register_repair(MapIssue.THICKEN, ThickenRepair.new())
	register_repair(MapIssue.RETHRESHOLD, RethresholdRepair.new())
	register_repair(MapIssue.DEEPEN_ZONE, DeepenZoneRepair.new())


## Replaces the attempt pipeline.
func set_steps(steps: Array[MapGenStep]) -> MapGenerator:
	_steps = steps.duplicate()
	return self


## Replaces the fallback pipeline.
func set_fallback_steps(steps: Array[MapGenStep]) -> MapGenerator:
	_fallback_steps = steps.duplicate()
	return self


## Appends a check; checks run (and repair) in registration order.
func register_check(check: MapCheck) -> MapGenerator:
	_checks.append(check)
	return self


## The repair for issues whose `repair` is `id` (replaces an earlier one).
func register_repair(id: StringName, repair: MapRepair) -> MapGenerator:
	_repairs[id] = repair
	return self


func generate(request: MapGenRequest) -> GeneratedBattleMap:
	var errors := request.validate()
	if not errors.is_empty():
		push_error("MapGenerator.generate needs a valid request: %s" % "; ".join(errors))
		return null
	var preset := request.preset
	var repairs_log: Array[String] = []
	for attempt in preset.max_attempts:
		var ctx := build_attempt(request, attempt)
		var metrics := _settle(ctx, preset.max_repair_rounds, repairs_log)
		if metrics != null:
			return _result(ctx, metrics, attempt, attempt + 1, repairs_log, false)
	var fallback := _context(request, preset.max_attempts)
	for step in _fallback_steps:
		step.run(fallback)
	return _result(fallback, _measure(fallback), preset.max_attempts, preset.max_attempts, repairs_log, true)


## One attempt's context after the steps, before any measuring or repair. For tools and tests.
func build_attempt(request: MapGenRequest, attempt: int) -> MapGenContext:
	var ctx := _context(request, attempt)
	for step in _steps:
		step.run(ctx)
	return ctx


static func _context(request: MapGenRequest, attempt: int) -> MapGenContext:
	var ctx := MapGenContext.new()
	ctx.request = request
	ctx.preset = request.preset
	ctx.random = MapGenRandom.new(request.seed, attempt)
	return ctx


## The repair rounds of one attempt: the final metrics on success, null when the attempt must reroll.
func _settle(ctx: MapGenContext, rounds: int, repairs_log: Array[String]) -> MapMetrics:
	for _round in rounds:
		var metrics := _measure(ctx)
		var issues := _first_failing(metrics, ctx)
		if issues.is_empty():
			return metrics
		for issue in issues:
			if issue.repair == MapIssue.REROLL:
				return null
		var changed := false
		for issue in issues:
			var repair: MapRepair = _repairs.get(issue.repair)
			if repair == null:
				push_error("MapGenerator has no repair '%s' (check '%s')" % [issue.repair, issue.check])
				return null
			if repair.apply(ctx, issue):
				changed = true
				repairs_log.append("%s→%s" % [issue.check, issue.repair])
		if not changed:
			return null
	var final := _measure(ctx)
	return final if _first_failing(final, ctx).is_empty() else null


func _measure(ctx: MapGenContext) -> MapMetrics:
	ctx.metrics = _measurer.measure(ctx)
	return ctx.metrics


## The issues of the first check that has any (empty when the map passes every check).
func _first_failing(metrics: MapMetrics, ctx: MapGenContext) -> Array[MapIssue]:
	for check in _checks:
		var issues := check.evaluate(metrics, ctx)
		if not issues.is_empty():
			return issues
	var none: Array[MapIssue] = []
	return none


static func _result(ctx: MapGenContext, metrics: MapMetrics, attempt: int, attempts: int,
		repairs_log: Array[String], fallback: bool) -> GeneratedBattleMap:
	metrics.repairs = repairs_log.duplicate()
	metrics.attempts = attempts
	metrics.used_fallback = fallback
	var out := GeneratedBattleMap.new()
	out.map = ctx.canvas.to_map_def(ctx.request.biome)
	out.biome = ctx.request.biome
	for slot in ctx.zones.size():
		var cells: Array[Vector2i] = []
		cells.assign(ctx.zones[slot])
		out.deploy_zones.append({"sides": ctx.request.alliances[slot].duplicate(), "cells": cells})
	out.sites = ctx.sites.duplicate()
	out.metrics = metrics
	out.seed = ctx.request.seed
	out.attempt = attempt
	out.generator_version = GENERATOR_VERSION
	out.preset_id = ctx.preset.id
	out.used_fallback = fallback
	out.symmetry = ctx.preset.symmetry
	return out
