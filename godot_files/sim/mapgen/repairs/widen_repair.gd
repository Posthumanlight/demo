class_name WidenRepair
extends MapRepair
## Widen (procedural-battle-maps.md §7): opens the issue's cells (a min cut or a route's narrowest cross-section)
## and their Chebyshev neighbours within `r` through `open_cell` (DEPLOY and OBJECTIVE untouched).
##
## The width the issue needs: `min_front_width` for a front-width issue, `choke_width.x` for a choke-width issue,
## else `issue.size`. With n issue cells, `r = max(1, ceil((need - n) / 2))`: the opening grows on both sides of
## the cut. A heuristic: the generator measures again.


func apply(ctx: MapGenContext, issue: MapIssue) -> bool:
	if issue.cells.is_empty():
		return false
	var need := _needed_width(ctx, issue)
	var r := maxi(1, (need - issue.cells.size() + 1) / 2)
	var changed := false
	for cell in issue.cells:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				changed = open_cell(ctx.canvas, cell + Vector2i(dx, dy)) or changed
	return changed


static func _needed_width(ctx: MapGenContext, issue: MapIssue) -> int:
	var constraints := ctx.preset.constraints_or_default()
	match issue.check:
		&"front_width":
			return maxi(constraints.min_front_width, issue.size)
		&"choke_width":
			return maxi(constraints.choke_width.x, issue.size)
	return issue.size
