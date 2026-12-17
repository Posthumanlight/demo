class_name SightLine
extends RefCounted
## The one line-tracing rule for line of sight (docs/design/attacks-and-damage.md §3.4), integer grid math only:
##   - a supercover line (GridLine) from the centre of one cell to the centre of another;
##   - the two end cells never block;
##   - any other cell the line passes through blocks if `blockers` says so;
##   - at an exact corner crossing, the line is blocked only if both cells beside the corner block.
## Line of sight, the line ability shape and the map generator's metrics all use it.


## True if nothing blocks the line from `from` to `to`.
static func is_clear(from: Vector2i, to: Vector2i, blockers: SightBlockers) -> bool:
	var line := GridLine.trace(from, to)
	for i in range(1, line.cells.size() - 1):
		if blockers.blocks(line.cells[i]):
			return false
	for pair: Array in line.corners:
		if blockers.blocks(pair[0]) and blockers.blocks(pair[1]):
			return false
	return true


## The same rule for a line walked one step at a time (the line ability): stepping from `prev` into the adjacent
## `cell` is blocked if `cell` blocks, or, on a diagonal step (an exact corner crossing), if both cells beside the
## corner block.
static func step_blocked(prev: Vector2i, cell: Vector2i, blockers: SightBlockers) -> bool:
	if blockers.blocks(cell):
		return true
	var step := cell - prev
	if step.x == 0 or step.y == 0:
		return false
	return blockers.blocks(prev + Vector2i(step.x, 0)) and blockers.blocks(prev + Vector2i(0, step.y))
