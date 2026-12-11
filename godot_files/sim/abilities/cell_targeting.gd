class_name CellTargeting
extends AbilityTargeting
## Aims at a cell; `shape` turns it into the affected cells and `area_filter` picks the affected units in
## them (abilities.md §5, §5.1): a unit is affected if any of its footprint cells is in the area. Friendly
## fire happens only if the filter includes friendly units. Commanders ignore range.

## Max distance in tiles from the user's footprint to the aimed cell; -1 means unlimited.
@export var range: int = -1
@export var shape: AreaShape
## Which units inside the area are affected.
@export var area_filter: TargetFilter


func check(state: RefCounted, user: RefCounted, target: AbilityTarget) -> OrderResult:
	var battle := state as BattleState
	var actor := user as BattleActor
	if target == null or target.is_unit():
		return OrderResult.fail(Code.INVALID_TARGET, "this ability is aimed at a cell")
	if not battle.grid.in_bounds(target.cell):
		return OrderResult.fail(Code.INVALID_TARGET, "cell %s is off the board" % target.cell)
	if not actor.is_commander() and range >= 0:
		var user_unit := actor as BattleUnit
		var distance := Footprint.distance(user_unit.anchor, user_unit.size(), target.cell, 1)
		if distance > range:
			return OrderResult.fail(Code.OUT_OF_RANGE, "cell %s is %d tiles away; range is %d" % [target.cell, distance, range])
	return shape.check_target(battle, actor, target.cell)


## Living units with a footprint cell in the area that pass `area_filter`, by footprint distance from the
## shape's origin, then id.
func affected(state: RefCounted, user: RefCounted, target: AbilityTarget) -> Array:
	var battle := state as BattleState
	var actor := user as BattleActor
	var out: Array = []
	if target == null or target.is_unit():
		return out
	var area: Dictionary[Vector2i, bool] = {}
	for cell in shape.cells(battle, actor, target.cell):
		area[cell] = true
	if area.is_empty():
		return out
	var origin := shape.origin(battle, actor, target.cell)
	var distance_of: Dictionary[int, int] = {}
	for unit in battle.sorted_units():
		if not area_filter.accepts(battle, actor, unit):
			continue
		for cell in unit.cells():
			if area.has(cell):
				out.append(unit)
				distance_of[unit.id] = Footprint.distance(origin, 1, unit.anchor, unit.size())
				break
	out.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool:
		if distance_of[a.id] != distance_of[b.id]:
			return distance_of[a.id] < distance_of[b.id]
		return a.id < b.id)
	return out


func area_cells(state: RefCounted, user: RefCounted, target: AbilityTarget) -> Array[Vector2i]:
	if target == null or target.is_unit():
		return []
	return shape.cells(state as BattleState, user as BattleActor, target.cell)


func validate(stats: StatRegistry, tags: TagRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	if range < -1:
		errors.append("targeting range must be -1 (unlimited) or at least 0, not %d" % range)
	if shape == null:
		errors.append("cell targeting needs a shape")
	else:
		errors.append_array(shape.validate(stats, tags))
	if area_filter == null:
		errors.append("cell targeting needs an area filter")
	else:
		errors.append_array(area_filter.validate(stats, tags))
	return errors
