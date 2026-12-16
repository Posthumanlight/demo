class_name TerrainPassableRule
extends MovementRule
## Ground movement: every cell the footprint enters must be passable terrain (§6.3).


func step_cost(ctx: MoveContext, from: Vector2i, to: Vector2i, cost: int) -> int:
	return cost if ctx.board.all_passable(ctx.entered_cells(from, to)) else BLOCKED
