class_name MovementRuleSet
extends MovementRule
## Composite of movement rules applied in order. The single definition of
## movement legality used by both Pathfinder and MoveOrderHandler.

var _rules: Array[MovementRule] = []


func _init(rules: Array[MovementRule] = []) -> void:
	_rules = rules.duplicate()


func add(rule: MovementRule) -> MovementRuleSet:
	_rules.append(rule)
	return self


## Cost of a single step including the base cost (2 orthogonal / 3 diagonal), or BLOCKED.
func cost_of_step(ctx: MoveContext, from: Vector2i, to: Vector2i) -> int:
	var dir := to - from
	# GridMath.step_base_cost and step_cost, inlined (hot path).
	var cost := GridMath.DIAG_COST if dir.x != 0 and dir.y != 0 else GridMath.ORTHO_COST
	for rule in _rules:
		cost = rule.step_cost(ctx, from, to, cost)
		if cost == BLOCKED:
			return BLOCKED
	return cost


func step_cost(ctx: MoveContext, from: Vector2i, to: Vector2i, cost: int) -> int:
	for rule in _rules:
		cost = rule.step_cost(ctx, from, to, cost)
		if cost == BLOCKED:
			return BLOCKED
	return cost


func can_stop(ctx: MoveContext, anchor: Vector2i) -> bool:
	for rule in _rules:
		if not rule.can_stop(ctx, anchor):
			return false
	return true


func ends_movement(ctx: MoveContext, anchor: Vector2i) -> bool:
	for rule in _rules:
		if rule.ends_movement(ctx, anchor):
			return true
	return false
