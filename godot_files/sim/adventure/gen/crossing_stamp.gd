class_name CrossingStamp
extends RefCounted
## A possible crossing between two regions: a straight corridor of 3 lanes and 6 rows with walls beside its 4 middle rows
## (strategic-map-generation.md §4.2). Rows are counted along the corridor from the centre: rows -2..0 belong to the
## territory it comes from, rows 1..3 to the one it leads to. The centre is in row 0, middle lane, so a guard there is
## next to every way through.

const FIRST_ROW := -2
const LAST_ROW := 3
const HALF_WIDTH := 1

var centre := Vector2i.ZERO
## Territories at the two ends.
var from := 0
var to := 0

## Along the corridor and across it.
var _along := Vector2i.RIGHT
var _across := Vector2i.DOWN


## Every legal place for a crossing, by pair of regions (lower index first), in row-major order. Legal: the corridor and
## the tiles around it lie in one territory at each end; the two middle rows may be mixed, `apply` gives them out.
static func all_places(ctx: WorldGenContext) -> Dictionary[Vector2i, Array]:
	var out: Dictionary[Vector2i, Array] = {}
	for tile in ctx.region_of.size():
		var cell := ctx.cell_at(tile)
		for along: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var before := cell - along
			var after := cell + along * 2
			if not ctx.in_bounds(before) or not ctx.in_bounds(after):
				continue
			var region_before := ctx.region_of[ctx.index(before)]
			var region_after := ctx.region_of[ctx.index(after)]
			if region_before == region_after or region_before == WorldGenContext.NONE \
					or region_after == WorldGenContext.NONE:
				continue
			var stamp := new()
			stamp.centre = cell
			stamp._along = along
			stamp._across = Vector2i(along.y, along.x)
			stamp.from = ctx.territory_of[ctx.index(before)]
			stamp.to = ctx.territory_of[ctx.index(after)]
			if stamp._is_legal(ctx):
				var pair := Vector2i(mini(region_before, region_after), maxi(region_before, region_after))
				if not out.has(pair):
					out[pair] = []
				out[pair].append(stamp)
	return out


## The corridor's tiles, row by row.
func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for row in range(FIRST_ROW, LAST_ROW + 1):
		for lane in range(-HALF_WIDTH, HALF_WIDTH + 1):
			out.append(_cell(row, lane))
	return out


## The corridor and the ring of tiles around it.
func area() -> Rect2i:
	var a := _cell(FIRST_ROW - 1, -HALF_WIDTH - 1)
	var b := _cell(LAST_ROW + 1, HALF_WIDTH + 1)
	return Rect2i(a, Vector2i.ONE).merge(Rect2i(b, Vector2i.ONE))


## The three tiles in front of each end.
func approach(at_start: bool) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for lane in range(-HALF_WIDTH, HALF_WIDTH + 1):
		out.append(_cell(FIRST_ROW - 1 if at_start else LAST_ROW + 1, lane))
	return out


## Whether both ends open onto tiles that are 1 in `reached`.
func leads_to(ctx: WorldGenContext, reached: PackedByteArray) -> bool:
	for at_start: bool in [true, false]:
		if not approach(at_start).any(func(cell: Vector2i) -> bool: return reached[ctx.index(cell)] == 1):
			return false
	return true


func has_same_ends(other: CrossingStamp) -> bool:
	return (from == other.from and to == other.to) or (from == other.to and to == other.from)


## Writes the corridor and its walls into the map.
func apply(ctx: WorldGenContext) -> void:
	for row in range(FIRST_ROW, LAST_ROW + 1):
		var owner := from if row <= 0 else to
		for lane in range(-HALF_WIDTH, HALF_WIDTH + 1):
			var tile := ctx.index(_cell(row, lane))
			ctx.territory_of[tile] = owner
			ctx.region_of[tile] = ctx.territory_plans[owner].region
	for row in range(FIRST_ROW + 1, LAST_ROW):
		for lane: int in [-HALF_WIDTH - 1, HALF_WIDTH + 1]:
			ctx.territory_of[ctx.index(_cell(row, lane))] = WorldGenContext.NONE


func _is_legal(ctx: WorldGenContext) -> bool:
	if not ctx.in_bounds(_cell(FIRST_ROW - 1, -HALF_WIDTH - 1)) or not ctx.in_bounds(_cell(LAST_ROW + 1, HALF_WIDTH + 1)):
		return false
	for row in range(FIRST_ROW - 1, LAST_ROW + 2):
		for lane in range(-HALF_WIDTH - 1, HALF_WIDTH + 2):
			var owner := ctx.territory_of[ctx.index(_cell(row, lane))]
			var is_ok := owner == from if row < 0 else owner == to
			if row == 0 or row == 1:
				is_ok = owner == from or owner == to
			if not is_ok:
				return false
	return true


func _cell(row: int, lane: int) -> Vector2i:
	return centre + _along * row + _across * lane
