class_name TerrainCostRule
extends MovementRule
## Ground movement: cost is multiplied by the highest move_cost_multiplier among
## the cells the footprint enters (§6.2). Assumes those cells are passable.


func step_cost(ctx: MoveContext, from: Vector2i, to: Vector2i, cost: int) -> int:
	var multiplier := 1
	for cell in ctx.entered_cells(from, to):
		multiplier = maxi(multiplier, ctx.grid().terrain_at(cell).move_cost_multiplier)
	return cost * multiplier
