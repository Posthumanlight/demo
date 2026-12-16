class_name LaneStep
extends MapGenStep
## Step 3 (procedural-battle-maps.md §5.3): carves the lanes between the deploy exits, cuts the gaps where they
## cross barriers, draws the choke lines and places the lane sites. Every write is an orbit write, so the
## lane set is closed under the symmetry: only representative lanes are carved, their images come free.
##
## **Lane i** joins `exits[0][i]` to the *opposite* exit: the slot-1 exit in the same row (FrameStep's rows make
## it `exits[1][i]` under MIRROR and `exits[1][lane_count-1-i]` under POINT). So the lanes run across the map
## without crossing each other, and each lane is either
## - the image of an earlier lane (POINT: lane n-1-i of lane i): not carved again; `ctx.lanes[i]` is that lane's
##   path mapped and walked back, and it shares its gap width, choke lines and site;
## - its own image (MIRROR: every lane; POINT: the middle lane): carved from its exit to the *meeting cell*, the
##   cell of the centre column the symmetry fixes nearest to the last waypoint's row (POINT: the centre), and
##   the image carves the other half; `ctx.lanes[i]` is the half followed by its image walked back;
## - otherwise (POINT: the lanes above the middle) carved whole, exit to exit.
## `ctx.lanes[i]` always runs from `exits[0][i]` to its opposite exit. Under POINT the derived lane n-1-i's
## path midpoint (index n/2) is the image of lane i's index n-1-n/2, which is lane i's midpoint only for an odd
## n: downstream code wants the lane sites, so it reads `ctx.sites`, never path midpoints. `_image` assumes a
## two-element group (POINT, MIRROR); a larger group (D2, ROT4) needs the lane pairing generalised.
##
## **Waypoints**: 1-3 in the representative half (the west half, x <= cx = (W-1)/2, a fundamental domain of
## POINT and MIRROR). Waypoint k of n sits at `x = x_lo + (cx - x_lo) * (k + 1) / n` (x_lo = the exit's column
## + 1) on the lane's row `lanes.row(i, lane_count, H)` (the exit's row: by default `(2i+1) * H / (2 * lane_count)`,
## or from `lanes.lateral`), each jittered by `roll(-wiggle, wiggle)` (x, then y)
## and clamped to the half and the map. A lane that is its own image ends at the meeting cell instead of its
## last waypoint. A waypoint on a BARRIER or DEPLOY cell is dropped (its draws still count), so lanes cross
## barrier bands straight.
##
## **Random draws**, in this fixed order: first, for each carved lane by index, `roll(1, 3)` (waypoint count), per
## waypoint `roll(-wiggle, wiggle)` for x then for y, then the lane's gap `roll(chokes.width.x, chokes.width.y)`;
## then, after every lane is carved, the lane-slot placement (SitePlacer.place per carved lane in index order, with
## SitePlacer's own draw order). Image lanes draw nothing. Nothing else draws: the noise seed is
## `MapGenRandom.mix64(request.seed + NOISE_SALT)`, and the centre fallback and the choke lines draw nothing.
## `lane_count == 0` draws and carves nothing: each `on_lane` slot's picks (`count.y`) count as skipped.
##
## **Gap width** (one per lane, kept in `ctx.choke_gaps`): the roll, raised to `max_footprint` when
## `narrow_lanes_ok` is false, or when `keep_big_route` is set and the lane is the middle lane
## (`lane_count / 2`) or has it as its image. **Symmetric gaps (ruling):** a gap centred on a cell whose line
## the symmetry reverses (the cell is fixed and `c + axis` maps to `c - axis`: POINT's centre, MIRROR's axis
## column for horizontal lines) must be symmetric, so an even gap *there* is gap + 1. For a barrier crossing the
## whole run (the lane's contiguous crossing of one band) takes the odd width when any of its cells is a
## reversing cell, so the opening lines up across the band (one row apart, a big unit could not pass); for a
## choke line only its centre cell matters (`_gap_offsets`). Every other gap (and its image, a separate gap) is
## exactly `ctx.choke_gaps[i]`, which records the width before this rule. A choke line never closes a gap cell or
## a gap cell's image.
##
## **Final widths are the measurer's**: a later lane whose crossing runs through an earlier lane's gap widens it
## with its own gap, and a choke line may squeeze the brush of a lane that loops back across it. The checks and
## repairs own the final route and choke widths.
##
## **Path** (a generation heuristic; legality is the measurer's job): A* over the cell grid, 8 directions in
## `GridMath.DIRECTIONS` order, ties FIFO (MinHeap). A step costs 10 orthogonal / 15 diagonal (x1.5) plus the
## entered cell's `noise * wiggle / 1024` (IntNoise, lattice `preset.noise_lattice`, octave 0) plus the spread
## penalty `30 / (1 + d)` for d = Chebyshev distance <= 3 to an already-carved LANE cell (0 beyond) plus 40 on a
## barrier cell (BARRIER, or cut out of a barrier by an earlier lane: a lane cuts its own gap rather than
## slipping through another lane's). Every cell is traversable (DEPLOY and OBJECTIVE too: they keep their role),
## but a diagonal step may not enter, leave or cut the corner of a barrier cell, so crossings are orthogonal
## runs. The heuristic is the octile distance (10 / 15), which never overestimates. The noise term is computed
## once per run. Segments are joined and loops cut, so a path never visits a cell twice.
##
## **Brush**: a square of side `width` (= max_footprint + width_extra) on every path cell, anchored at
## `cell - ((width-1)/2, (width-1)/2)`: centred for odd widths, one extra row/column right and down for even
## ones. A unit of side s <= width anchored at `cell - ((s-1)/2, (s-1)/2)` lies inside it. On a diagonal step the
## two orthogonal corner cells get the brush too, so that unit can take every step without cutting corners. The
## brush writes LANE over FREE cells only: DEPLOY, OBJECTIVE, KEEP_OPEN and BARRIER keep their roles.
##
## **Barrier crossings** (progress ruling): each run of path cells on barrier cells keeps its barrier except a
## gap of the lane's gap width, perpendicular to the run's entry step and anchored like the brush (offsets
## -(g-1)/2 .. g/2 around each run cell, g the run's effective width, see above); those BARRIER cells become
## LANE.
##
## **Choke lines** (`chokes.per_lane` per carved lane, drawn after every lane is carved and the sites are
## placed): one cell thick, perpendicular to the lane at a path cell of its middle third (path indices
## (n-1)/3 .. 2(n-1)/3), spanning the brush plus 2 cells on each side, with the lane's gap (anchored like the
## brush) left open (FREE gap cells become LANE). The line writes BARRIER over FREE and LANE cells only, never on
## the lane's own path and never on cells of another lane's brush or gaps. Line k aims at path index
## `(n-1) * (per_lane + k + 2) / (3 * (per_lane + 1))` (one line: the midpoint); the chosen index is the nearest
## one whose path runs straight and orthogonal there with a line over FREE/LANE cells only, else the nearest
## straight one, else the nearest; ties go to the lower index, and lines of one lane stay more than 2 path cells
## apart. The image lane gets the images of the lines; a lane that is its own image gets each line's image too
## (the same line when it sits on the meeting cell).
##
## **Lane sites** (the preset's `on_lane` objective slots): once every lane is carved, SitePlacer.place runs for
## each carved lane in index order (the representative lanes, see SitePlacer); its picks are path cells of that
## lane inside the slot's depth band, and the orbit adds the twins (the image lanes' sites).
##
## **At least one site** (§5.2): after every slot is placed (lane slots here, area slots by BlueprintStep), and on
## the `lane_count == 0` path too, `SitePlacer.place_centre_fallback` places the centre cell when the map has no
## site yet. It runs before the choke lines, which never write over OBJECTIVE cells.

const ORTHO_COST := 10
const DIAGONAL_COST := 15
const BARRIER_COST := 40
const SPREAD_COST := 30
const SPREAD_RANGE := 3
const LINE_MARGIN := 2
const NOISE_SALT := 0x4C414E45 # "LANE"
const _UNREACHED := 0x3FFFFFFF


func run(ctx: MapGenContext) -> void:
	ctx.lanes.clear()
	ctx.choke_gaps.clear()
	if ctx.lane_count <= 0:
		_skip_lane_slots(ctx)
		SitePlacer.place_centre_fallback(ctx)
		return
	var lanes := ctx.preset.lanes_or_default()
	var chokes := ctx.preset.chokes_or_default()
	var max_footprint := ctx.request.max_footprint
	var width := max_footprint + lanes.width_extra
	var middle := ctx.lane_count / 2
	var noise := _noise_terms(ctx)
	var owners := {}
	var cut := {}
	var carved: Array[int] = []
	for i in ctx.lane_count:
		var from: Vector2i = ctx.exits[0][i]
		var to := _opposite_exit(ctx, i)
		var source := _source_lane(ctx, to)
		if source < i:
			# The image of an earlier lane: already carved by that lane's orbit writes.
			ctx.choke_gaps.append(ctx.choke_gaps[source])
			ctx.lanes.append(_image_path(ctx, ctx.lanes[source]))
			continue
		carved.append(i)
		var waypoints := _waypoints(ctx, i, from, lanes.wiggle)
		var gap := ctx.random.roll(chokes.width.x, chokes.width.y)
		if not lanes.narrow_lanes_ok or (chokes.keep_big_route and (i == middle or source == middle)):
			gap = maxi(gap, max_footprint)
		if source == i:
			# Its own image: carve to a cell the symmetry fixes; the image carves the other half.
			var meet := _meeting_cell(ctx, waypoints[waypoints.size() - 1].y)
			waypoints.resize(waypoints.size() - 1)
			ctx.choke_gaps.append(gap)
			var half := _carve(ctx, noise, from, meet, width, _usable(ctx, waypoints), gap, owners, 1 << i, cut)
			ctx.lanes.append(_joined_with_image(ctx, half))
		else:
			ctx.choke_gaps.append(gap)
			ctx.lanes.append(_carve(ctx, noise, from, to, width, _usable(ctx, waypoints), gap, owners, 1 << i,
					cut))
	_place_lane_sites(ctx, carved)
	SitePlacer.place_centre_fallback(ctx)
	if chokes.per_lane > 0:
		for i in carved:
			_choke_lines(ctx, i, chokes.per_lane, width, owners)


## Carves one lane from `from` through `waypoints` to `to` with a `width` brush and returns its path (from -> to).
## Barrier crossings get a gap of `crossing_gap` cells (0: the brush width). It draws nothing from ctx.random.
## Public for AddLaneRepair.
func carve_lane(ctx: MapGenContext, from: Vector2i, to: Vector2i, width: int,
		waypoints: Array[Vector2i] = [], crossing_gap: int = 0) -> Array[Vector2i]:
	var gap := crossing_gap if crossing_gap > 0 else width
	return _carve(ctx, _noise_terms(ctx), from, to, width, waypoints, gap, {}, 0, {})


## The slot-1 exit in the same row as lane i's slot-0 exit (exits[1][i] under MIRROR,
## exits[1][lane_count-1-i] under POINT); exits[1][i] when no exit shares the row.
func _opposite_exit(ctx: MapGenContext, lane: int) -> Vector2i:
	var from: Vector2i = ctx.exits[0][lane]
	for exit: Vector2i in ctx.exits[1]:
		if exit.y == from.y:
			return exit
	return ctx.exits[1][lane]


## The lane whose slot-0 exit is the image of `to` (a lane's end): the lane itself when it is its own image, an
## earlier one when it is that lane's image, a later one when that lane is its image, or lane_count when there is
## none (the lane is carved whole).
func _source_lane(ctx: MapGenContext, to: Vector2i) -> int:
	var image := _image(ctx, to)
	for j in ctx.lane_count:
		if ctx.exits[0][j] == image:
			return j
	return ctx.lane_count


## All the lane's waypoints (draws included), before dropping the unusable ones.
func _waypoints(ctx: MapGenContext, lane: int, exit: Vector2i, wiggle: int) -> Array[Vector2i]:
	var size := ctx.canvas.size
	var count := ctx.random.roll(1, 3)
	var x_lo := exit.x + 1
	var x_hi := maxi((size.x - 1) / 2, x_lo)
	var row := ctx.preset.lanes_or_default().row(lane, ctx.lane_count, size.y)
	var out: Array[Vector2i] = []
	for k in count:
		var jx := ctx.random.roll(-wiggle, wiggle)
		var jy := ctx.random.roll(-wiggle, wiggle)
		var base_x := x_lo + (x_hi - x_lo) * (k + 1) / count
		out.append(Vector2i(clampi(base_x + jx, x_lo, x_hi), clampi(row + jy, 0, size.y - 1)))
	return out


## Waypoints on BARRIER or DEPLOY cells are dropped.
func _usable(ctx: MapGenContext, waypoints: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in waypoints:
		var role := ctx.canvas.role_at(cell)
		if role != CellRole.BARRIER and role != CellRole.DEPLOY:
			out.append(cell)
	return out


## The cell on the centre column that is its own image, nearest to `row` (ties: the lower row). POINT has one,
## the centre; MIRROR fixes the whole column. Needs odd W and H (every MapSizeClass is odd): an even map has no
## fixed cell.
func _meeting_cell(ctx: MapGenContext, row: int) -> Vector2i:
	var size := ctx.canvas.size
	assert(size.x % 2 == 1 and size.y % 2 == 1, "LaneStep needs an odd map size, got %s" % size)
	var cx := (size.x - 1) / 2
	var best := Vector2i(cx, (size.y - 1) / 2)
	var best_distance := size.y + 1
	for y in size.y:
		var cell := Vector2i(cx, y)
		if _image(ctx, cell) == cell and absi(y - row) < best_distance:
			best = cell
			best_distance = absi(y - row)
	return best


## The cell's image under the symmetry's non-identity element (the cell itself when fixed). The M9 groups
## (POINT, MIRROR) have exactly one.
func _image(ctx: MapGenContext, cell: Vector2i) -> Vector2i:
	for img in ctx.symmetry.images(cell, ctx.canvas.size):
		if img != cell:
			return img
	return cell


## True when the symmetry maps the line through `centre` along `axis` onto itself reversed (centre fixed,
## centre + axis -> centre - axis): POINT at the centre for both axes, MIRROR on the axis column for x.
func _reverses(ctx: MapGenContext, centre: Vector2i, axis: Vector2i) -> bool:
	return _image(ctx, centre + axis) == centre - axis


## Ruling: a gap centred on a cell whose line the symmetry reverses must be symmetric, so an even gap there is
## gap + 1. Elsewhere the gap is as given.
func _effective_gap(ctx: MapGenContext, centre: Vector2i, axis: Vector2i, gap: int) -> int:
	if gap % 2 == 0 and _reverses(ctx, centre, axis):
		return gap + 1
	return gap


## The gap's offsets along `axis` around `centre`, anchored like the brush (-(g-1)/2 .. g/2) for the effective
## width g (always symmetric when g is odd).
func _gap_offsets(ctx: MapGenContext, centre: Vector2i, axis: Vector2i, gap: int) -> Array[int]:
	var g := _effective_gap(ctx, centre, axis, gap)
	var out: Array[int] = []
	for offset in range(-(g - 1) / 2, g / 2 + 1):
		out.append(offset)
	return out


## The image of `path`, reversed (so it starts at the image of the path's end).
func _image_path(ctx: MapGenContext, path: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k in range(path.size() - 1, -1, -1):
		out.append(_image(ctx, path[k]))
	return out


## `half` ends on a fixed cell; the whole lane is `half` followed by its image walked back.
func _joined_with_image(ctx: MapGenContext, half: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = half.duplicate()
	var back := _image_path(ctx, half)
	for k in range(1, back.size()):
		out.append(back[k])
	return out


## `owners` maps a cell to the bitmask of the lanes whose brush or gap covers it (orbit-closed); `mask` is this
## lane's bit (0: not tracked). `cut` holds the cells earlier crossings cut out of a barrier (orbit-closed): they
## still cost and count as barrier, so a lane cuts its own gap instead of slipping through another lane's.
func _carve(ctx: MapGenContext, noise: PackedInt32Array, from: Vector2i, to: Vector2i, width: int,
		waypoints: Array[Vector2i], gap: int, owners: Dictionary, mask: int, cut: Dictionary) -> Array[Vector2i]:
	var barrier := _barrier_cells(ctx, cut)
	var field := _cost_field(ctx, noise, barrier)
	var path: Array[Vector2i] = [from]
	var index := {from: 0}
	var targets: Array[Vector2i] = waypoints.duplicate()
	targets.append(to)
	for target in targets:
		var segment := _search(ctx.canvas.size, field, barrier, path[path.size() - 1], target)
		for k in range(1, segment.size()):
			var cell := segment[k]
			if index.has(cell):
				var keep: int = index[cell] + 1
				for j in range(keep, path.size()):
					index.erase(path[j])
				path.resize(keep)
			else:
				index[cell] = path.size()
				path.append(cell)
	_stamp(ctx, path, width, owners, mask)
	_cut_crossings(ctx, path, gap, barrier, owners, mask, cut)
	return path


## Per cell (row-major): the noise term `noise * wiggle / 1024`. It never changes during a run, so run() computes
## it once. With wiggle <= 1 it is 0 everywhere (noise <= 1023), so the noise is not evaluated at all.
func _noise_terms(ctx: MapGenContext) -> PackedInt32Array:
	var size := ctx.canvas.size
	var wiggle := ctx.preset.lanes_or_default().wiggle
	var terms := PackedInt32Array()
	terms.resize(size.x * size.y)
	if wiggle * IntNoise.MAX_VALUE / IntNoise.FIXED == 0:
		return terms
	var noise_seed := MapGenRandom.mix64(ctx.request.seed + NOISE_SALT)
	var lattice := ctx.preset.noise_lattice
	for y in size.y:
		for x in size.x:
			terms[y * size.x + x] = IntNoise.value(noise_seed, Vector2i(x, y), lattice, 0) * wiggle / IntNoise.FIXED
	return terms


## Per cell (row-major): the cost of entering it on top of the step cost.
func _cost_field(ctx: MapGenContext, noise: PackedInt32Array, barrier: PackedByteArray) -> PackedInt32Array:
	var spread := _lane_distance(ctx)
	var field := noise.duplicate()
	for i in field.size():
		if spread[i] <= SPREAD_RANGE:
			field[i] += SPREAD_COST / (1 + spread[i])
		if barrier[i] == 1:
			field[i] += BARRIER_COST
	return field


## Chebyshev distance to the nearest LANE cell, capped at SPREAD_RANGE + 1 (multi-source 8-way BFS).
func _lane_distance(ctx: MapGenContext) -> PackedInt32Array:
	var size := ctx.canvas.size
	var dist := PackedInt32Array()
	dist.resize(size.x * size.y)
	dist.fill(SPREAD_RANGE + 1)
	var queue: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			var cell := Vector2i(x, y)
			if ctx.canvas.role_at(cell) == CellRole.LANE:
				dist[y * size.x + x] = 0
				queue.append(cell)
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		var d := dist[at.y * size.x + at.x]
		if d >= SPREAD_RANGE:
			continue
		for dir in GridMath.DIRECTIONS:
			var to := at + dir
			if ctx.canvas.in_bounds(to) and dist[to.y * size.x + to.x] > d + 1:
				dist[to.y * size.x + to.x] = d + 1
				queue.append(to)
	return dist


## Per cell (row-major): 1 on BARRIER cells and on cells an earlier crossing cut out of a barrier.
func _barrier_cells(ctx: MapGenContext, cut: Dictionary) -> PackedByteArray:
	var size := ctx.canvas.size
	var out := PackedByteArray()
	out.resize(size.x * size.y)
	for y in size.y:
		for x in size.x:
			var cell := Vector2i(x, y)
			if ctx.canvas.role_at(cell) == CellRole.BARRIER or cut.has(cell):
				out[y * size.x + x] = 1
	return out


## A* from `start` to `goal`; the path includes both ends. The grid is always connected (every cell can be
## entered orthogonally), so the goal is always reached.
func _search(size: Vector2i, field: PackedInt32Array, barrier: PackedByteArray, start: Vector2i,
		goal: Vector2i) -> Array[Vector2i]:
	var n := size.x * size.y
	var best := PackedInt32Array()
	best.resize(n)
	best.fill(_UNREACHED)
	var parent := PackedInt32Array()
	parent.resize(n)
	parent.fill(-1)
	var closed := PackedByteArray()
	closed.resize(n)
	var heap := MinHeap.new()
	best[start.y * size.x + start.x] = 0
	heap.push(_octile(start, goal), start)
	while not heap.is_empty():
		var at: Vector2i = heap.pop()
		var ai := at.y * size.x + at.x
		if closed[ai] == 1:
			continue
		closed[ai] = 1
		if at == goal:
			break
		for dir in GridMath.DIRECTIONS:
			var to := at + dir
			if to.x < 0 or to.y < 0 or to.x >= size.x or to.y >= size.y:
				continue
			var ti := to.y * size.x + to.x
			if closed[ti] == 1:
				continue
			var step := ORTHO_COST
			if dir.x != 0 and dir.y != 0:
				if barrier[ai] == 1 or barrier[ti] == 1 or barrier[at.y * size.x + to.x] == 1 \
						or barrier[to.y * size.x + at.x] == 1:
					continue
				step = DIAGONAL_COST
			var cost := best[ai] + step + field[ti]
			if cost < best[ti]:
				best[ti] = cost
				parent[ti] = ai
				heap.push(cost + _octile(to, goal), to)
	var out: Array[Vector2i] = []
	var ci := goal.y * size.x + goal.x
	while ci != -1:
		out.append(Vector2i(ci % size.x, ci / size.x))
		ci = parent[ci]
	out.reverse()
	return out


static func _octile(a: Vector2i, b: Vector2i) -> int:
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	return ORTHO_COST * maxi(dx, dy) + (DIAGONAL_COST - ORTHO_COST) * mini(dx, dy)


func _stamp(ctx: MapGenContext, path: Array[Vector2i], width: int, owners: Dictionary, mask: int) -> void:
	for k in path.size():
		var cell := path[k]
		_brush(ctx, cell, width, owners, mask)
		if k > 0:
			var prev := path[k - 1]
			if prev.x != cell.x and prev.y != cell.y:
				_brush(ctx, Vector2i(cell.x, prev.y), width, owners, mask)
				_brush(ctx, Vector2i(prev.x, cell.y), width, owners, mask)


func _brush(ctx: MapGenContext, centre: Vector2i, width: int, owners: Dictionary, mask: int) -> void:
	var low := centre - Vector2i((width - 1) / 2, (width - 1) / 2)
	for dy in width:
		for dx in width:
			var cell := low + Vector2i(dx, dy)
			if not ctx.canvas.in_bounds(cell):
				continue
			_own(ctx, owners, mask, cell)
			if ctx.canvas.role_at(cell) == CellRole.FREE:
				ctx.canvas.write_role(cell, CellRole.LANE)


func _own(ctx: MapGenContext, owners: Dictionary, mask: int, cell: Vector2i) -> void:
	if mask == 0:
		return
	for img in ctx.symmetry.images(cell, ctx.canvas.size):
		owners[img] = owners.get(img, 0) | mask


## `barrier` is the A* barrier layer (BARRIER cells and earlier cuts) the path was searched on.
func _cut_crossings(ctx: MapGenContext, path: Array[Vector2i], gap: int, barrier: PackedByteArray,
		owners: Dictionary, mask: int, cut: Dictionary) -> void:
	var width := ctx.canvas.size.x
	var runs: Array[Vector2i] = [] # (first, last) path indices of each barrier run
	var k := 0
	while k < path.size():
		if barrier[path[k].y * width + path[k].x] == 0:
			k += 1
			continue
		var first := k
		while k < path.size() and barrier[path[k].y * width + path[k].x] == 1:
			k += 1
		runs.append(Vector2i(first, k - 1))
	for run in runs:
		var step := Vector2i(1, 0)
		if run.x > 0:
			step = path[run.x] - path[run.x - 1]
		elif run.y < path.size() - 1:
			step = path[run.y + 1] - path[run.y]
		var across := Vector2i(0, 1) if step.y == 0 else Vector2i(1, 0)
		# One width for the whole run, so the opening lines up across the band: odd when any run cell is a
		# reversing cell (its gap must be symmetric there), else exactly `gap`.
		var run_gap := gap
		for i in range(run.x, run.y + 1):
			run_gap = maxi(run_gap, _effective_gap(ctx, path[i], across, gap))
		for i in range(run.x, run.y + 1):
			for offset in range(-(run_gap - 1) / 2, run_gap / 2 + 1):
				var cell := path[i] + across * offset
				if ctx.canvas.in_bounds(cell) and ctx.canvas.role_at(cell) == CellRole.BARRIER:
					ctx.canvas.write_role(cell, CellRole.LANE)
					_own(ctx, owners, mask, cell)
					for img in ctx.symmetry.images(cell, ctx.canvas.size):
						cut[img] = true


## The `on_lane` slots' sites: SitePlacer picks per representative (carved) lane; the image lanes' sites come
## from the orbit.
func _place_lane_sites(ctx: MapGenContext, carved: Array[int]) -> void:
	var slots: Array[MapGenObjectiveSlot] = []
	for slot in ctx.preset.objectives:
		if slot.on_lane:
			slots.append(slot)
	if slots.is_empty():
		return
	for i in carved:
		SitePlacer.place(ctx, slots, i)


## No lanes were rolled: every `on_lane` slot's picks (`count.y` each, no draw) are counted as skipped.
func _skip_lane_slots(ctx: MapGenContext) -> void:
	for slot in ctx.preset.objectives:
		if slot.on_lane:
			ctx.skipped_site_picks += slot.count.y


func _choke_lines(ctx: MapGenContext, lane: int, per_lane: int, width: int, owners: Dictionary) -> void:
	var path: Array[Vector2i] = ctx.lanes[lane]
	var n := path.size()
	var lo := maxi((n - 1) / 3, 1)
	var hi := mini(2 * (n - 1) / 3 + 1, n - 1) # exclusive
	if lo >= hi:
		return
	var gap: int = ctx.choke_gaps[lane]
	var own := {}
	for cell in path:
		for img in ctx.symmetry.images(cell, ctx.canvas.size):
			own[img] = true
	var used: Array[int] = []
	for k in per_lane:
		var target := clampi((n - 1) * (per_lane + k + 2) / (3 * (per_lane + 1)), lo, hi - 1)
		var index := _pick_line(ctx, path, lo, hi, target, used, width)
		if index < 0:
			continue
		used.append(index)
		var cell := path[index]
		var across := _line_axis(path, index)
		# The gap cells and their images first: the line's orbit writes must never close one of them.
		var open := {}
		for offset in _gap_offsets(ctx, cell, across, gap):
			var c := cell + across * offset
			if not ctx.canvas.in_bounds(c):
				continue
			for img in ctx.symmetry.images(c, ctx.canvas.size):
				open[img] = true
			if ctx.canvas.role_at(c) == CellRole.FREE:
				ctx.canvas.write_role(c, CellRole.LANE)
		for offset in _line_offsets(width):
			var c := cell + across * offset
			if not ctx.canvas.in_bounds(c) or open.has(c):
				continue
			var role := ctx.canvas.role_at(c)
			if role != CellRole.FREE and role != CellRole.LANE:
				continue
			if own.has(c) or (owners.get(c, 0) & ~(1 << lane)) != 0:
				continue
			ctx.canvas.write_role(c, CellRole.BARRIER)


## The path index for a choke line (see the class doc), or -1 when every index is taken.
func _pick_line(ctx: MapGenContext, path: Array[Vector2i], lo: int, hi: int, target: int, used: Array[int],
		width: int) -> int:
	var best := -1
	var best_tier := 3
	var best_distance := 0
	for index in range(lo, hi):
		var near_used := false
		for u in used:
			if absi(u - index) <= 2:
				near_used = true
		if near_used:
			continue
		var step_in := path[index] - path[index - 1]
		var step_out := path[index + 1] - path[index]
		var tier := 2
		if step_in == step_out and (step_in.x == 0 or step_in.y == 0):
			tier = 0 if _line_clean(ctx, path[index], _line_axis(path, index), width) else 1
		var distance := absi(index - target)
		if best < 0 or tier < best_tier or (tier == best_tier and distance < best_distance):
			best = index
			best_tier = tier
			best_distance = distance
	return best


## The line runs across the lane: vertical where the lane runs mostly along x, else horizontal.
static func _line_axis(path: Array[Vector2i], index: int) -> Vector2i:
	var d := path[index + 1] - path[index - 1]
	return Vector2i(0, 1) if absi(d.x) >= absi(d.y) else Vector2i(1, 0)


static func _line_offsets(width: int) -> Array[int]:
	var out: Array[int] = []
	for offset in range(-(width - 1) / 2 - LINE_MARGIN, width / 2 + LINE_MARGIN + 1):
		out.append(offset)
	return out


func _line_clean(ctx: MapGenContext, cell: Vector2i, across: Vector2i, width: int) -> bool:
	for offset in _line_offsets(width):
		var c := cell + across * offset
		if ctx.canvas.in_bounds(c):
			var role := ctx.canvas.role_at(c)
			if role != CellRole.FREE and role != CellRole.LANE:
				return false
	return true
