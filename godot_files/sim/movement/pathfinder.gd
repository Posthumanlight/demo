class_name Pathfinder
extends RefCounted
## Integer Dijkstra over footprint anchors (docs/design/combat-map.md §6, §11).
## Proposes paths for the client and AI; legality is enforced by MoveOrderHandler
## using the same MovementRuleSet, so the two can never disagree on the rules.

var _rules_factory: MovementRulesFactory


func _init(rules_factory: MovementRulesFactory) -> void:
	_rules_factory = rules_factory


const UNLIMITED := -1  ## `budget` value meaning "no budget check"


## The movement rules this pathfinder applies to `unit` (null if its mode is not registered). Lets analysis
## code (e.g. the map generator's anchor graph) use exactly the rules the search uses.
func rules_for(unit: BattleUnit) -> MovementRuleSet:
	return _rules_factory.for_unit(unit)


func reachable(state: BattleState, unit: BattleUnit) -> Reachability:
	return search(state, unit, [unit.anchor], unit.move_budget())


## Multi-source Dijkstra: every source starts at cost 0 (sources are not moves, so
## `ends_movement` is skipped for them). `budget` UNLIMITED = explore everything legal.
func search(state: BattleState, unit: BattleUnit, sources: Array[Vector2i], budget: int = UNLIMITED) -> Reachability:
	var result := Reachability.new(sources, unit.size())
	var rules := _rules_factory.for_unit(unit)
	if rules == null:
		return result
	var ctx := MoveContext.new(state, unit)
	var frontier := MinHeap.new()
	for source in sources:
		frontier.push(0, source)

	while not frontier.is_empty():
		var cost := frontier.peek_priority()
		var anchor: Vector2i = frontier.pop()
		if cost > result.cost_to(anchor):
			continue  # stale entry: a cheaper way was found after this was queued
		if not result.is_source(anchor) and rules.ends_movement(ctx, anchor):
			continue
		for dir in GridMath.DIRECTIONS:
			var next := anchor + dir
			var step := rules.cost_of_step(ctx, anchor, next)
			if step == MovementRule.BLOCKED:
				continue
			var total := cost + step
			if budget != UNLIMITED and total > budget:
				continue
			if not result.is_reachable(next) or total < result.cost_to(next):
				result.record(next, total, anchor)
				frontier.push(total, next)

	for anchor in result.reachable_anchors():
		if rules.can_stop(ctx, anchor):
			result.mark_stoppable(anchor)
	return result
