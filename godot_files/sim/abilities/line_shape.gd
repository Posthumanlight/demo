class_name LineShape
extends AreaShape
## A straight line from the user toward the aimed cell, `length` cells outside the user's footprint (or, with
## `measured_as_range`, as far as an attack of range `length` reaches), stopped by line-of-sight-blocking terrain
## (abilities.md §5.1). Only width 1 is supported.
##   - Origin: the user's footprint cell nearest the aimed cell (GridMath.distance; ties: smaller y, then x).
##   - A GridLine.trace from the origin through the aimed cell, extended past it; footprint cells don't count.
##   - It stops before the first cell whose terrain blocks line of sight, or at an exact corner where both cells
##     beside it block (SightLine.step_blocked over TerrainSightBlockers: the line-of-sight rule), or at the edge
##     of the board. Units never stop it (it pierces); low walls and forest don't either.
## Needs a unit user (a commander has no footprint) and an aimed cell outside the user's own footprint.

const Code = OrderResult.Code

@export var length: int = 1
@export var width: int = 1
## False: `length` counts cells, whatever the direction. True: `length` is a range in tiles, measured from the
## footprint like attack range (a diagonal step counts 1.5: length 10 is 10 cells straight, 7 on a full diagonal).
@export var measured_as_range: bool = false


func cells(state: BattleState, user: BattleActor, target_cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not check_target(state, user, target_cell).is_ok():
		return out
	var unit := user as BattleUnit
	var start := _nearest_footprint_cell(unit, target_cell)
	# Scaling the direction keeps the trace on the same ray; this many steps always reaches `length` cells
	# outside the footprint (every step advances at least one cell along the major axis).
	var far := start + (target_cell - start) * (length + unit.size())
	var blockers := TerrainSightBlockers.create(state.grid)
	var prev := start
	for cell in GridLine.trace(start, far).cells:
		if cell == start:
			continue
		if Footprint.contains(unit.anchor, unit.size(), cell):
			prev = cell
			continue
		if not state.grid.in_bounds(cell) or SightLine.step_blocked(prev, cell, blockers):
			break
		if measured_as_range and Footprint.distance(unit.anchor, unit.size(), cell, 1) > length:
			break
		out.append(cell)
		if not measured_as_range and out.size() >= length:
			break
		prev = cell
	return out


func origin(_state: BattleState, user: BattleActor, target_cell: Vector2i) -> Vector2i:
	var unit := user as BattleUnit
	if unit == null:
		return target_cell
	return _nearest_footprint_cell(unit, target_cell)


func check_target(_state: BattleState, user: BattleActor, target_cell: Vector2i) -> OrderResult:
	var unit := user as BattleUnit
	if unit == null:
		return OrderResult.fail(Code.INVALID_TARGET, "a line starts from its user's footprint; this user has none")
	if Footprint.contains(unit.anchor, unit.size(), target_cell):
		return OrderResult.fail(Code.INVALID_TARGET, "a line can't be aimed inside its user's own footprint")
	return OrderResult.ok()


func validate(_stats: StatRegistry, _tags: TagRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	if length < 1:
		errors.append("line length must be at least 1")
	if width != 1:
		errors.append("line width %d is not supported (only width 1)" % width)
	return errors


## The footprint cell nearest `target_cell`; Footprint.cells is row-major, so the first minimum wins ties
## by smaller y, then smaller x.
static func _nearest_footprint_cell(unit: BattleUnit, target_cell: Vector2i) -> Vector2i:
	var best := unit.anchor
	var best_distance := -1
	for cell in Footprint.cells(unit.anchor, unit.size()):
		var d := GridMath.distance(cell - target_cell)
		if best_distance < 0 or d < best_distance:
			best = cell
			best_distance = d
	return best
