class_name NoCornerCuttingRule
extends MovementRule
## Ground movement: a diagonal step is allowed only if both orthogonal corner
## positions could be passed through (§6.4). "Could be passed through" is
## delegated to the transit rules, so the definition is not duplicated here.

var _transit: MovementRuleSet


func _init(transit: MovementRuleSet) -> void:
	_transit = transit


func step_cost(ctx: MoveContext, from: Vector2i, to: Vector2i, cost: int) -> int:
	var dir := to - from
	if not GridMath.is_diagonal(dir):
		return cost
	for corner in Footprint.corner_anchors(from, dir):
		if _transit.step_cost(ctx, from, corner, GridMath.ORTHO_COST) == BLOCKED:
			return BLOCKED
	return cost
