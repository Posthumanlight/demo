class_name FreeLandingRule
extends MovementRule
## A unit may stop only where its whole footprint is passable terrain and free
## of any other unit, friendly or hostile (§6.5, §7 landing).


func can_stop(ctx: MoveContext, anchor: Vector2i) -> bool:
	var cells := Footprint.cells(anchor, ctx.size())
	return ctx.all_passable(cells) and ctx.state.occupancy.are_free(cells, ctx.unit.id)
