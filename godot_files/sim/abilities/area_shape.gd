class_name AreaShape
extends Resource
## The cells an area ability affects around the aimed cell (abilities.md §5.1). Abstract: SingleShape,
## SquareShape and LineShape. Shapes are integer grid math with a fixed cell order; cells off the board are
## dropped. Pure: they never change battle state.
## Not referenced by AbilityDef (only CellTargeting holds it), so typing BattleState here makes no cycle.


## The affected cells for `user` aiming at `target_cell`, in the shape's fixed order.
func cells(_state: BattleState, _user: BattleActor, _target_cell: Vector2i) -> Array[Vector2i]:
	push_error("AreaShape.cells() not overridden")
	return []


## Where affected units are measured from (abilities.md §5.1): the aimed cell unless the shape says otherwise.
func origin(_state: BattleState, _user: BattleActor, target_cell: Vector2i) -> Vector2i:
	return target_cell


## Shape-specific legality of aiming at `target_cell` (e.g. a line can't be aimed inside its user).
func check_target(_state: BattleState, _user: BattleActor, _target_cell: Vector2i) -> OrderResult:
	return OrderResult.ok()


## Errors in the shape's parameters, checked when the holder compiles.
func validate(_stats: StatRegistry, _tags: TagRegistry) -> PackedStringArray:
	return PackedStringArray()
