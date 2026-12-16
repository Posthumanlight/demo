class_name UnitBlockingRule
extends MovementRule
## Ground movement: hostile units block; friendly units may be passed through (§6.3).
## Stopping on friendly units is prevented separately by FreeLandingRule.


func step_cost(ctx: MoveContext, from: Vector2i, to: Vector2i, cost: int) -> int:
	if not ctx.board_has_units:
		return cost  # nothing on the board can block (hot path for searches on an empty board)
	return BLOCKED if ctx.any_hostile(ctx.entered_cells(from, to)) else cost
