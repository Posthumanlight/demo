class_name LineOfSight
extends RefCounted
## Line of sight on the grid (docs/design/attacks-and-damage.md §3). Pure grid math: never physics.
##   - A cell's blocking height is max(terrain height, height of the unit on it). Every unit blocks
##     (friendly, hostile, flying) except the shooter and the target themselves.
##   - A cell blocks if 0 < blocking height >= max(shooter height, target height).
##   - At an exact corner crossing, the line is blocked only if both cells beside the corner block.
##   - Multi-tile units: clear if any shooter cell has a clear line to any target cell.
## No inner classes on purpose: an inner class that refers back to its outer class_name makes a
## script reference cycle that Godot reports as leaked at exit.


## True if `shooter`, standing at `shooter_anchor` (its real anchor or a hypothetical one), can see `target`.
static func has_line(state: BattleState, shooter: BattleUnit, shooter_anchor: Vector2i, target: BattleUnit) -> bool:
	var threshold := maxi(unit_height(shooter), unit_height(target))
	for from in Footprint.cells(shooter_anchor, shooter.size()):
		for to in target.cells():
			if _is_clear(state, shooter, shooter_anchor, target, threshold, from, to):
				return true
	return false


## A unit's height for line of sight (the `height` profile stat; defaults to its size).
static func unit_height(unit: BattleUnit) -> int:
	return unit.stats.value(StatIds.HEIGHT)


static func _is_clear(state: BattleState, shooter: BattleUnit, shooter_anchor: Vector2i, target: BattleUnit,
		threshold: int, from: Vector2i, to: Vector2i) -> bool:
	var line := GridLine.trace(from, to)
	for cell in line.cells:
		if _blocks(state, shooter, shooter_anchor, target, threshold, cell):
			return false
	for pair: Array in line.corners:
		if _blocks(state, shooter, shooter_anchor, target, threshold, pair[0]) \
				and _blocks(state, shooter, shooter_anchor, target, threshold, pair[1]):
			return false
	return true


static func _blocks(state: BattleState, shooter: BattleUnit, shooter_anchor: Vector2i, target: BattleUnit,
		threshold: int, cell: Vector2i) -> bool:
	if not state.grid.in_bounds(cell):
		return false
	if Footprint.contains(shooter_anchor, shooter.size(), cell) or Footprint.contains(target.anchor, target.size(), cell):
		return false
	var height := state.grid.obstacle_height_at(cell)
	var occupant_id := state.occupancy.unit_at(cell)
	if occupant_id != OccupancyMap.EMPTY and occupant_id != shooter.id and occupant_id != target.id:
		height = maxi(height, unit_height(state.unit(occupant_id)))
	return height_blocks(height, threshold)


## The per-cell blocking rule: a cell whose blocking height is `height` blocks a line whose threshold
## (max of the two ends' heights) is `threshold`. Height 0 never blocks.
static func height_blocks(height: int, threshold: int) -> bool:
	return height > 0 and height >= threshold


## True if the terrain alone at `cell` blocks a line with this `threshold` (units ignored; e.g. a piercing
## line ability). Cells off the board never block.
static func terrain_blocks(state: BattleState, cell: Vector2i, threshold: int) -> bool:
	return state.grid.in_bounds(cell) and height_blocks(state.grid.obstacle_height_at(cell), threshold)
