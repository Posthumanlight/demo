class_name ThickenRepair
extends MapRepair
## Thicken (procedural-battle-maps.md §7): grows obstacles at the issue's cells (a route's narrowest
## cross-section), turning FREE, passable cells into HIGH_OBSTACLE with orbit writes. Only FREE cells change:
## DEPLOY, OBJECTIVE, LANE and KEEP_OPEN never do.
##
## - The gap it keeps: `choke_width.y` cells for a choke-too-wide issue (the middle of the row-major issue cells,
##   start `(n - keep) / 2`), none otherwise (too many routes: the extra route is closed).
## - Written: every issue cell outside the gap (including the issue cells right next to it), and every further
##   8-neighbour of one, except neighbours within one step of a gap cell or of a gap cell's image (so the gap's
##   approaches stay open). Gap cells and their images are never written.
## A heuristic: the generator measures again.


func apply(ctx: MapGenContext, issue: MapIssue) -> bool:
	if issue.cells.is_empty():
		return false
	var canvas := ctx.canvas
	var keep := 0
	if issue.check == &"choke_width":
		keep = mini(ctx.preset.constraints_or_default().choke_width.y, issue.cells.size())
	var start := (issue.cells.size() - keep) / 2
	var gap: Dictionary[Vector2i, bool] = {}
	var near_gap: Dictionary[Vector2i, bool] = {}
	for k in range(start, start + keep):
		var cell := issue.cells[k]
		for img in canvas.symmetry.images(cell, canvas.size):
			gap[img] = true
			near_gap[img] = true
			for dir in GridMath.DIRECTIONS:
				near_gap[img + dir] = true
	var targets: Array[Vector2i] = []
	for cell in issue.cells:
		if gap.has(cell):
			continue
		targets.append(cell)
		for dir in GridMath.DIRECTIONS:
			var n := cell + dir
			if not near_gap.has(n) and not targets.has(n):
				targets.append(n)
	var changed := false
	for cell in targets:
		if canvas.in_bounds(cell) and canvas.role_at(cell) == CellRole.FREE \
				and not is_blocking(canvas.terrain_at(cell)):
			canvas.write_terrain(cell, TerrainRole.HIGH_OBSTACLE)
			changed = true
	return changed
