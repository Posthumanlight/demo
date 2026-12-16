class_name RethresholdRepair
extends MapRepair
## Re-threshold (procedural-battle-maps.md §7): re-deals the FREE cells' terrain from the kept noise
## (`ctx.fill_values`) with `ctx.fill_weights` nudged toward the violated shape ranges, through FillStep's own
## assignment (`FillStep.assign_free`; ruling: DRY). No new noise and no smoothing. Feature stamps on FREE cells are
## dealt over like any FREE cell. The preset is never changed.
##
## The gaps come from `ctx.metrics` (the latest measurement) and the constraints. A share is a percent of the
## whole map, a weight a percent of the FREE cells, so a gap of g points moves weights by
## `ceil(g * cells / free_cells)`:
## - blocking below / above its range: the largest blocking weight (HIGH, LOW, WATER on ties) grows / the blocking
##   weights shrink, the largest first;
## - rough below / above: the ROUGH weight grows / shrinks;
## - open below / above: the non-open weights shrink (largest first) / the largest grows;
## - a sightline over `max_sightline`: the largest blocking weight grows by SIGHTLINE_STEP.
## Weights stay in 0..100 and sum to at most 100 (the largest is cut first).
## All violated ranges are nudged in one application, and only once per measurement
## (`MapRepair.first_use_of_metrics`): ShapeCheck's further issues in the same round are answered with "no change".

const SIGHTLINE_STEP := 5
const BLOCKING: Array[int] = [TerrainRole.HIGH_OBSTACLE, TerrainRole.LOW_OBSTACLE, TerrainRole.WATER]
const NON_OPEN: Array[int] = [TerrainRole.HIGH_OBSTACLE, TerrainRole.LOW_OBSTACLE, TerrainRole.WATER,
		TerrainRole.ROUGH]
const ROUGH_ONLY: Array[int] = [TerrainRole.ROUGH]


func apply(ctx: MapGenContext, _issue: MapIssue) -> bool:
	var metrics := ctx.metrics
	if metrics == null or ctx.fill_values.is_empty() or not first_use_of_metrics(ctx, &"rethreshold"):
		return false
	var canvas := ctx.canvas
	var free := 0
	for cell in canvas.cells():
		if canvas.role_at(cell) == CellRole.FREE:
			free += 1
	if free == 0:
		return false
	var total := canvas.size.x * canvas.size.y
	var c := ctx.preset.constraints_or_default()
	var weights: Dictionary[int, int] = {}
	weights.assign(ctx.fill_weights)
	_nudge(weights, BLOCKING, _scaled(_gap(metrics.blocking_pct, c.blocking_pct), total, free))
	_nudge(weights, ROUGH_ONLY, _scaled(_gap(metrics.rough_pct, c.rough_pct), total, free))
	_nudge(weights, NON_OPEN, -_scaled(_gap(metrics.open_pct, c.open_pct), total, free))
	if c.max_sightline > 0 and metrics.max_sightline > c.max_sightline:
		_nudge(weights, BLOCKING, SIGHTLINE_STEP)
	var sum := 0
	for role: int in weights:
		sum += weights[role]
	if sum > 100:
		_nudge(weights, NON_OPEN, 100 - sum)
	ctx.fill_weights.assign(weights)
	var before := canvas.to_ascii()
	FillStep.assign_free(ctx, weights)
	return canvas.to_ascii() != before


## How far `value` is from `allowed`: positive when it must grow, negative when it must shrink, 0 inside.
static func _gap(value: int, allowed: Vector2i) -> int:
	if value < allowed.x:
		return allowed.x - value
	if value > allowed.y:
		return allowed.y - value
	return 0


## A map-share gap in points as a FREE-cell weight change, rounded away from zero.
static func _scaled(gap: int, total: int, free: int) -> int:
	if gap == 0:
		return 0
	var magnitude := (absi(gap) * total + free - 1) / free
	return magnitude if gap > 0 else -magnitude


## Adds `delta` to the largest weight of `roles` (the first on ties, the first role if all are 0), or takes -delta
## from them, largest first, down to 0. Capped at 100.
static func _nudge(weights: Dictionary[int, int], roles: Array[int], delta: int) -> void:
	if delta > 0:
		var role := _largest(weights, roles)
		weights[role] = mini(weights.get(role, 0) + delta, 100)
		return
	var left := -delta
	while left > 0:
		var role := _largest(weights, roles)
		var w: int = weights.get(role, 0)
		if w == 0:
			return
		var take := mini(w, left)
		weights[role] = w - take
		left -= take


static func _largest(weights: Dictionary[int, int], roles: Array[int]) -> int:
	var best := roles[0]
	for role in roles:
		if weights.get(role, 0) > weights.get(best, 0):
			best = role
	return best
