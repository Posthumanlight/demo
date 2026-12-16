class_name DeepenZoneRepair
extends MapRepair
## Deepen zone (procedural-battle-maps.md §7): adds one column to both deploy zones. Zone 0's next column
## (x = its depth) becomes DEPLOY and OPEN with orbit writes, so zone 1 grows by the image column; site tiles and
## their reserved OBJECTIVE cells are skipped. `ctx.zones` is rebuilt row-major (zone 0: DEPLOY cells west of
## the centre column, zone 1: east of it). Bounded: a zone never gets deeper than `(W - 1) / 2 - 1` columns, so
## the zones never meet; at the bound it does nothing. FrameStep already sizes the zones from the army's area
## (FrameStep.depth_for, same bound), so this repair is a safety net, not the way big armies get room.
## It does not re-check the sites' spacing: the new column may come within `SitePlacer.deploy_clearance` of a site
## tile, so the site's clear area can end up touching the zone (its reserved cells themselves never become DEPLOY).
## Because FrameStep sizes the zones before any site is placed, that is rare.


func apply(ctx: MapGenContext, _issue: MapIssue) -> bool:
	var canvas := ctx.canvas
	var size := canvas.size
	var depth := ctx.zone_depth()
	if depth >= (size.x - 1) / 2 - 1:
		return false
	var changed := false
	for y in size.y:
		var cell := Vector2i(depth, y)
		if canvas.role_at(cell) == CellRole.OBJECTIVE:
			continue
		canvas.write_role(cell, CellRole.DEPLOY)
		canvas.write_terrain(cell, TerrainRole.OPEN)
		changed = true
	if not changed:
		return false
	var cx := (size.x - 1) / 2
	var west: Array[Vector2i] = []
	var east: Array[Vector2i] = []
	for cell in canvas.cells():
		if canvas.role_at(cell) != CellRole.DEPLOY:
			continue
		if cell.x < cx:
			west.append(cell)
		elif cell.x > cx:
			east.append(cell)
	ctx.zones = [west, east]
	return true
