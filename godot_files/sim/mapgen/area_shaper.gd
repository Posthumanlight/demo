class_name AreaShaper
extends RefCounted
## Shapes one keep-open or barrier area (procedural-battle-maps.md §5.2).
##
## 1. Base rect from permille: `x0 = W * x / 1000`, `x1 = W * (x + w) / 1000` (exclusive), same for y.
## 2. Grow: `grow_x` / `grow_y` each move BOTH mirrored edges outward by `size * value / 1000` cells (negative
##    shrinks), clamped to the map. The value is drawn from `ctx.random` only when the range is not a single
##    value; x is drawn first, then y.
## 3. Roughen (no draws): cells within `rough_depth` (Chebyshev) of the outline of the WRITTEN base area (the
##    rect joined with its images), inside or outside, flip when the integer noise at the cell's orbit
##    representative is below `rough_pct`. A cell is near the outline when an in-map cell that close is on the
##    other side; off-map cells are ignored, so an edge on the map border is never eroded. The effective depth is
##    capped per actual size so that `depth * 2 < smaller side` (the core is never touched). Measuring against
##    the written area (ruling, Task 3 review) keeps a rect that is not its own image (one cell off on odd sizes)
##    from flipping cells deeper than `rough_depth`.
##
## Returns REPRESENTATIVE cells (one per orbit, row-major); the caller writes them with orbit writes, so the
## written area is exactly symmetric. A cell's membership is decided per orbit: it is in the base area when any
## image of it is inside the rect; the base area is orbit-closed, so every image gets the same flip decision.

const NOISE_SALT := 0x4152 # "AR"
const NOISE_LATTICE := 2


static func cells(ctx: MapGenContext, rule: MapGenAreaRule, rule_index: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var size := ctx.canvas.size
	var r := rule.rect_permille
	var x0 := size.x * r.position.x / 1000
	var x1 := size.x * (r.position.x + r.size.x) / 1000
	var y0 := size.y * r.position.y / 1000
	var y1 := size.y * (r.position.y + r.size.y) / 1000
	var gx := _draw(ctx, rule.grow_x)
	var gy := _draw(ctx, rule.grow_y)
	if gx != 0:
		var dx := size.x * gx / 1000
		x0 = maxi(x0 - dx, 0)
		x1 = mini(x1 + dx, size.x)
	if gy != 0:
		var dy := size.y * gy / 1000
		y0 = maxi(y0 - dy, 0)
		y1 = mini(y1 + dy, size.y)
	if x1 <= x0 or y1 <= y0:
		return out
	var depth := mini(rule.rough_depth, (mini(x1 - x0, y1 - y0) - 1) / 2)
	var threshold := rule.rough_pct * IntNoise.FIXED / 100
	var rough := depth > 0 and threshold > 0
	var noise_seed := MapGenRandom.mix64(ctx.random.base_seed + NOISE_SALT + rule_index)
	var rect := Rect2i(x0, y0, x1 - x0, y1 - y0)
	var sym := ctx.canvas.symmetry
	var base := _base_area(ctx, rect)
	for cell in ctx.canvas.cells():
		if sym.representative(cell, size) != cell:
			continue
		var member := base[cell.y * size.x + cell.x] == 1
		if rough and _near_outline(base, size, cell, depth) \
				and IntNoise.value(noise_seed, cell, NOISE_LATTICE, 0) < threshold:
			member = not member
		if member:
			out.append(cell)
	return out


## The written base area (row-major, 1 = member): the cells with an image inside `rect`, i.e. the rect joined with
## its images. Orbit-closed.
static func _base_area(ctx: MapGenContext, rect: Rect2i) -> PackedByteArray:
	var size := ctx.canvas.size
	var out := PackedByteArray()
	out.resize(size.x * size.y)
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			for img in ctx.canvas.symmetry.images(Vector2i(x, y), size):
				out[img.y * size.x + img.x] = 1
	return out


## True when an in-map cell within Chebyshev `depth` of `cell` lies on the other side of the base area's outline
## (off-map cells are ignored, so an edge on the map border is never eroded). The base area is orbit-closed and
## the map symmetric, so every image of `cell` gets the same answer.
static func _near_outline(base: PackedByteArray, size: Vector2i, cell: Vector2i, depth: int) -> bool:
	var own := base[cell.y * size.x + cell.x]
	for y in range(maxi(cell.y - depth, 0), mini(cell.y + depth + 1, size.y)):
		for x in range(maxi(cell.x - depth, 0), mini(cell.x + depth + 1, size.x)):
			if base[y * size.x + x] != own:
				return true
	return false


## One draw per non-degenerate range; a single value costs nothing.
static func _draw(ctx: MapGenContext, range_permille: Vector2i) -> int:
	if range_permille.x < range_permille.y:
		return ctx.random.roll(range_permille.x, range_permille.y)
	return range_permille.x
