class_name Pathfinder
extends RefCounted
## Integer Dijkstra over footprint anchors (docs/design/combat-map.md §6, §11).
## Proposes paths for the client and AI; legality is enforced by MoveOrderHandler
## using the same MovementRuleSet, so the two can never disagree on the rules.

var _rules_factory: MovementRulesFactory


func _init(rules_factory: MovementRulesFactory) -> void:
	_rules_factory = rules_factory


func reachable(state: BattleState, unit: BattleUnit) -> Reachability:
	var result := Reachability.new(unit.anchor, unit.size())
	var rules := _rules_factory.for_unit(unit)
	if rules == null:
		return result
	var ctx := MoveContext.new(state, unit)
	var budget := unit.move_budget()
	var frontier := MinHeap.new()
	frontier.push(0, unit.anchor)

	while not frontier.is_empty():
		var cost := frontier.peek_priority()
		var anchor: Vector2i = frontier.pop()
		if cost > result.cost_to(anchor):
			continue  # stale entry: a cheaper way was found after this was queued
		if anchor != unit.anchor and rules.ends_movement(ctx, anchor):
			continue
		for dir in GridMath.DIRECTIONS:
			var next := anchor + dir
			var step := rules.cost_of_step(ctx, anchor, next)
			if step == MovementRule.BLOCKED:
				continue
			var total := cost + step
			if total > budget:
				continue
			if not result.is_reachable(next) or total < result.cost_to(next):
				result.record(next, total, anchor)
				frontier.push(total, next)

	for anchor in result.reachable_anchors():
		if rules.can_stop(ctx, anchor):
			result.mark_stoppable(anchor)
	return result
