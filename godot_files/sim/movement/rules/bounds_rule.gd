class_name BoundsRule
extends MovementRule
## The whole footprint must stay on the board, while moving and when stopping.


func step_cost(ctx: MoveContext, _from: Vector2i, to: Vector2i, cost: int) -> int:
	return cost if ctx.grid().footprint_in_bounds(to, ctx.size()) else BLOCKED


func can_stop(ctx: MoveContext, anchor: Vector2i) -> bool:
	return ctx.grid().footprint_in_bounds(anchor, ctx.size())
