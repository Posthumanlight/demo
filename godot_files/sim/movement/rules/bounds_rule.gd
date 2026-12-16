class_name BoundsRule
extends MovementRule
## The whole footprint must stay on the board, while moving and when stopping.


func step_cost(ctx: MoveContext, _from: Vector2i, to: Vector2i, cost: int) -> int:
	# BattleGrid.footprint_in_bounds via the context's cached max_anchor (hot path).
	var limit := ctx.max_anchor
	return cost if to.x >= 0 and to.y >= 0 and to.x <= limit.x and to.y <= limit.y else BLOCKED


func can_stop(ctx: MoveContext, anchor: Vector2i) -> bool:
	return ctx.board.footprint_in_bounds(anchor, ctx.unit_size)
