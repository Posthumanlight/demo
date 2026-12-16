class_name TerrainCostRule
extends MovementRule
## Ground movement: cost is multiplied by the highest move_cost_multiplier among
## the cells the footprint enters (§6.2). Assumes those cells are passable.


func step_cost(ctx: MoveContext, from: Vector2i, to: Vector2i, cost: int) -> int:
	return cost * maxi(1, ctx.board.max_move_cost(ctx.entered_cells(from, to)))
