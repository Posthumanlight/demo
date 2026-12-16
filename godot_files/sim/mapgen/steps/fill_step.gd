class_name FillStep
extends MapGenStep
## Step 4 (procedural-battle-maps.md §5.4): terrain for every cell. It makes NO random draws; the noise seed is a
## hash of the attempt's generator seed (`ctx.random.base_seed`), so a fill never shifts the later steps' rolls.
##
## Roles:
## - BARRIER -> HIGH_OBSTACLE (the preset's blocking terrain). DEPLOY and OBJECTIVE -> OPEN.
## - FREE: noise (`IntNoise.field`, two octaves, `preset.noise_lattice`; kept in `ctx.fill_values`) over the FREE
##   *representatives*, row-major. The (value, index) pairs are sorted ascending and the roles are dealt from the
##   top: HIGH_OBSTACLE takes the highest values, then LOW_OBSTACLE, WATER, ROUGH; the rest is OPEN. Each role gets
##   exactly `floor(count * weight / 100)` representatives, written with orbit writes. The weights are
##   `ctx.fill_weights`, a copy of `preset.fill_weights` (a re-threshold repair re-deals with a nudged copy:
##   `assign_free`).
## - LANE: OPEN, except ROUGH on the top `fill_weights[ROUGH]` % (by noise) of the lane representatives when
##   `lanes.rough_allowed`. KEEP_OPEN: the same top-% rule over the KEEP_OPEN representatives.
##
## Smoothing (`smooth`): `preset.smoothing_rounds` rounds of a cellular automaton on FREE cells only, each computed
## from a snapshot of the round's start. A non-blocking FREE cell with >= 5 of its 8 neighbours blocking becomes
## blocking, taking the most common blocking terrain among its in-bounds neighbours (ties: HIGH, LOW, WATER; HIGH
## if none). A blocking FREE cell with <= 1 blocking neighbour becomes OPEN. Out of bounds counts as blocking.
## Blocking = LOW_OBSTACLE, HIGH_OBSTACLE, WATER.

const NOISE_OCTAVES := 2
const NOISE_SALT := 0x4E4F495345
## Dealing order from the highest noise value down.
const DEAL_ORDER: Array[int] = [TerrainRole.HIGH_OBSTACLE, TerrainRole.LOW_OBSTACLE, TerrainRole.WATER,
		TerrainRole.ROUGH]
const _TALLY_ORDER: Array[int] = [TerrainRole.HIGH_OBSTACLE, TerrainRole.LOW_OBSTACLE, TerrainRole.WATER]


func run(ctx: MapGenContext) -> void:
	var canvas := ctx.canvas
	var size := canvas.size
	ctx.fill_values = IntNoise.field(MapGenRandom.mix64(ctx.random.base_seed + NOISE_SALT), size,
			ctx.preset.noise_lattice, NOISE_OCTAVES)
	ctx.fill_weights.clear()
	ctx.fill_weights.assign(ctx.preset.fill_weights)
	var lane: Array[Vector2i] = []
	var keep_open: Array[Vector2i] = []
	for rep in canvas.representatives():
		match canvas.role_at(rep):
			CellRole.FREE:
				pass
			CellRole.LANE:
				lane.append(rep)
				canvas.write_terrain(rep, TerrainRole.OPEN)
			CellRole.KEEP_OPEN:
				keep_open.append(rep)
				canvas.write_terrain(rep, TerrainRole.OPEN)
			CellRole.BARRIER:
				canvas.write_terrain(rep, TerrainRole.HIGH_OBSTACLE)
			_:
				canvas.write_terrain(rep, TerrainRole.OPEN)
	assign_free(ctx, ctx.fill_weights)
	var rough_percent: int = ctx.preset.fill_weights.get(TerrainRole.ROUGH, 0)
	if ctx.preset.lanes_or_default().rough_allowed:
		_rough_on_top(ctx, lane, rough_percent)
	_rough_on_top(ctx, keep_open, rough_percent)
	smooth(ctx)


## The cellular-automaton rounds on FREE cells (see the class doc).
func smooth(ctx: MapGenContext) -> void:
	var canvas := ctx.canvas
	var size := canvas.size
	var free: Array[Vector2i] = []
	for rep in canvas.representatives():
		if canvas.role_at(rep) == CellRole.FREE:
			free.append(rep)
	for _round in ctx.preset.smoothing_rounds:
		var snapshot := PackedByteArray()
		snapshot.resize(size.x * size.y)
		for y in size.y:
			for x in size.x:
				snapshot[y * size.x + x] = canvas.terrain_at(Vector2i(x, y))
		var changes: Array[int] = []
		for rep in free:
			changes.append(_smoothed(snapshot, size, rep))
		for i in free.size():
			canvas.write_terrain(free[i], changes[i])


func _smoothed(snapshot: PackedByteArray, size: Vector2i, cell: Vector2i) -> int:
	var current := snapshot[cell.y * size.x + cell.x]
	var blocking := 0
	var tally := {}
	for dir in GridMath.DIRECTIONS:
		var n := cell + dir
		if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y:
			blocking += 1
			continue
		var terrain := snapshot[n.y * size.x + n.x]
		if _TALLY_ORDER.has(terrain):
			blocking += 1
			tally[terrain] = tally.get(terrain, 0) + 1
	if _TALLY_ORDER.has(current):
		return TerrainRole.OPEN if blocking <= 1 else current
	if blocking < 5:
		return current
	var best: int = TerrainRole.HIGH_OBSTACLE
	var best_count := 0
	for terrain in _TALLY_ORDER:
		var n: int = tally.get(terrain, 0)
		if n > best_count:
			best = terrain
			best_count = n
	return best


## Cells ascending by (noise value, row-major index).
static func _ranked(ctx: MapGenContext, cells: Array[Vector2i]) -> Array[Vector2i]:
	var values := ctx.fill_values
	var width := ctx.canvas.size.x
	var out := cells.duplicate()
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var va := values[a.y * width + a.x]
		var vb := values[b.y * width + b.x]
		return va < vb or (va == vb and (a.y < b.y or (a.y == b.y and a.x < b.x))))
	return out


## Deals the FREE representatives' terrain from `ctx.fill_values` with `weights` (TerrainRole -> percent; see the
## class doc), with orbit writes. Only FREE cells are written; no smoothing. Public for RethresholdRepair, which
## re-deals with nudged weights instead of drawing new noise.
static func assign_free(ctx: MapGenContext, weights: Dictionary[int, int]) -> void:
	var free: Array[Vector2i] = []
	for rep in ctx.canvas.representatives():
		if ctx.canvas.role_at(rep) == CellRole.FREE:
			free.append(rep)
	var ranked := _ranked(ctx, free)
	var end := ranked.size()
	for cell in ranked:
		ctx.canvas.write_terrain(cell, TerrainRole.OPEN)
	for terrain in DEAL_ORDER:
		var count: int = ranked.size() * weights.get(terrain, 0) / 100
		for i in range(end - count, end):
			ctx.canvas.write_terrain(ranked[i], terrain)
		end -= count


func _rough_on_top(ctx: MapGenContext, cells: Array[Vector2i], percent: int) -> void:
	var ranked := _ranked(ctx, cells)
	var count := ranked.size() * percent / 100
	for i in range(ranked.size() - count, ranked.size()):
		ctx.canvas.write_terrain(ranked[i], TerrainRole.ROUGH)
