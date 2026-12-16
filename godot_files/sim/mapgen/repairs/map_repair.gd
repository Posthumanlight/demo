class_name MapRepair
extends RefCounted
## One way to fix a map that failed a check (procedural-battle-maps.md §7). MapGenerator looks a repair up by the
## issue's `repair` id. A repair is a heuristic: it edits the canvas (or the zones) and the generator measures
## again, so legality is always the measurer's. Every write is an orbit write, so the map stays symmetric.
## DEPLOY and OBJECTIVE cells never become blocking.


## Fixes `issue` on `ctx`. Returns true if it changed what is measured (terrain or zones); false means it could
## do nothing (the generator then rerolls instead of measuring the same map again).
func apply(_ctx: MapGenContext, _issue: MapIssue) -> bool:
	push_error("MapRepair.apply must be overridden")
	assert(false, "MapRepair.apply must be overridden")
	return false


## Once per measurement (ruling): a repair that steers by `ctx.metrics` (add lane, re-threshold) acts at most
## once per measurement. One check can raise several issues for the same repair in one round (ShapeCheck one per
## violated range, RouteCheck for size 1 and the largest size), and every one of them would otherwise re-apply the
## same, now stale, gaps on top of the first nudge. True the first time `key` asks about the current `ctx.metrics`
## (always true while unmeasured); false for a repeat, which the repair answers with "no change".
static func first_use_of_metrics(ctx: MapGenContext, key: StringName) -> bool:
	if ctx.metrics == null:
		return true
	if ctx.metrics_acted.get(key) == ctx.metrics:
		return false
	ctx.metrics_acted[key] = ctx.metrics
	return true


static func is_blocking(terrain: int) -> bool:
	return terrain == TerrainRole.LOW_OBSTACLE or terrain == TerrainRole.HIGH_OBSTACLE \
			or terrain == TerrainRole.WATER


## Opens a cell for good (orbit writes): blocking terrain becomes OPEN, and a FREE or BARRIER role becomes LANE so
## a later thicken or re-threshold can't close it again. DEPLOY and OBJECTIVE cells (always open) and cells off
## the map are left alone. Returns true if the terrain changed.
static func open_cell(canvas: MapCanvas, cell: Vector2i) -> bool:
	if not canvas.in_bounds(cell):
		return false
	var role := canvas.role_at(cell)
	if role == CellRole.DEPLOY or role == CellRole.OBJECTIVE:
		return false
	if role == CellRole.FREE or role == CellRole.BARRIER:
		canvas.write_role(cell, CellRole.LANE)
	if is_blocking(canvas.terrain_at(cell)):
		canvas.write_terrain(cell, TerrainRole.OPEN)
		return true
	return false
