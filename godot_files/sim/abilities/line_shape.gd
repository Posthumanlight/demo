class_name LineShape
extends AreaShape
## A straight line from the user toward the aimed cell, `length` cells outside the user's footprint, stopped
## by line-of-sight-blocking terrain (abilities.md §5.1). Only width 1 is supported.
##   - Origin: the user's footprint cell nearest the aimed cell (GridMath.distance; ties: smaller y, then x).
##   - A GridLine.trace from the origin through the aimed cell, extended past it; footprint cells don't count.
##   - It stops before the first cell whose terrain blocks line of sight for the user's height
##     (LineOfSight.terrain_blocks, the same per-cell rule), or at an exact corner where both cells beside it
##     block, or at the edge of the board. Units never stop it (it pierces).
## Needs a unit user (a commander has no footprint) and an aimed cell outside the user's own footprint.

const Code = OrderResult.Code

@export var length: int = 1
@export var width: int = 1


func cells(state: BattleState, user: BattleActor, target_cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not check_target(state, user, target_cell).is_ok():
		return out
	var unit := user as BattleUnit
	var start := _nearest_footprint_cell(unit, target_cell)
	# Scaling the direction keeps the trace on the same ray; this many steps always reaches `length` cells
	# outside the footprint (every step advances at least one cell along the major axis).
	var far := start + (target_cell - start) * (length + unit.size())
	var threshold := LineOfSight.unit_height(unit)
	var prev := start
	for cell in GridLine.trace(start, far).cells:
		if cell == start:
			continue
		if Footprint.contains(unit.anchor, unit.size(), cell):
			prev = cell
			continue
		if not state.grid.in_bounds(cell) or _step_blocked(state, unit, prev, cell, threshold):
			break
		out.append(cell)
		if out.size() >= length:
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


## Does entering `cell` from `prev` cross blocking terrain? The cell itself, or (on a diagonal step through
## an exact corner) both cells beside the corner, as in line of sight. The user's own cells never block.
static func _step_blocked(state: BattleState, unit: BattleUnit, prev: Vector2i, cell: Vector2i, threshold: int) -> bool:
	if _cell_blocks(state, unit, cell, threshold):
		return true
	var step := cell - prev
	if step.x == 0 or step.y == 0:
		return false
	return _cell_blocks(state, unit, prev + Vector2i(step.x, 0), threshold) \
		and _cell_blocks(state, unit, prev + Vector2i(0, step.y), threshold)


static func _cell_blocks(state: BattleState, unit: BattleUnit, cell: Vector2i, threshold: int) -> bool:
	return not Footprint.contains(unit.anchor, unit.size(), cell) and LineOfSight.terrain_blocks(state, cell, threshold)
