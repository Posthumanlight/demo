class_name UnitTargeting
extends AbilityTargeting
## Aims at one unit (or, with `allow_corpses`, a destroyed stack) that passes `filter` (abilities.md §5).
## Commanders ignore range and line of sight (commanders-in-battle.md §4). Unit users measure range with
## Footprint.distance and line of sight with LineOfSight.can_see, like attacks (attacks-and-damage.md §2–§3).
## With `allow_corpses`, a unit id with no living unit resolves to that stack's corpse; the filter applies to it
## as to a living unit, and it is a target only if it has somewhere to come back (BattleState.return_anchor,
## else NO_FREE_SPACE). Range and line of sight to a corpse are measured from where it lay.

## Which units are valid targets.
@export var filter: TargetFilter
## Max distance in tiles from the user's footprint; -1 means unlimited.
@export var range: int = -1
@export var requires_line_of_sight: bool = false
## Corpses of destroyed stacks are valid targets too (resurrect).
@export var allow_corpses: bool = false


func check(state: RefCounted, user: RefCounted, target: AbilityTarget) -> OrderResult:
	var battle := state as BattleState
	var actor := user as BattleActor
	if target == null or not target.is_unit():
		return OrderResult.fail(Code.INVALID_TARGET, "this ability is aimed at a unit")
	var unit := _target_unit(battle, target)
	if unit == null:
		var what := "a living unit or a corpse" if allow_corpses else "a living unit"
		return OrderResult.fail(Code.UNKNOWN_TARGET, "unit %d is not %s" % [target.unit_id, what])
	if not filter.accepts(battle, actor, unit):
		return OrderResult.fail(Code.INVALID_TARGET, "unit %d is not a valid target for this ability" % unit.id)
	if battle.corpse(unit.id) == unit and battle.return_anchor(unit) == Reachability.NO_ANCHOR:
		var message := "no free cells within %d tiles of unit %d's corpse" % [BattleState.CORPSE_RETURN_DISTANCE, unit.id]
		return OrderResult.fail(Code.NO_FREE_SPACE, message)
	if actor.is_commander():
		return OrderResult.ok()
	var user_unit := actor as BattleUnit
	if range >= 0:
		var distance := Footprint.distance(user_unit.anchor, user_unit.size(), unit.anchor, unit.size())
		if distance > range:
			return OrderResult.fail(Code.OUT_OF_RANGE, "unit %d is %d tiles away; range is %d" % [unit.id, distance, range])
	if requires_line_of_sight and not LineOfSight.can_see(battle, user_unit, user_unit.anchor, unit):
		return OrderResult.fail(Code.NO_LINE_OF_SIGHT, "no line of sight to unit %d" % unit.id)
	return OrderResult.ok()


## Just the target (a living unit, or with `allow_corpses` a corpse).
func affected(state: RefCounted, _user: RefCounted, target: AbilityTarget) -> Array:
	var unit := _target_unit(state as BattleState, target)
	return [] if unit == null else [unit]


## The target's cells; for a corpse, the cells it would come back to.
func area_cells(state: RefCounted, _user: RefCounted, target: AbilityTarget) -> Array[Vector2i]:
	var battle := state as BattleState
	var unit := _target_unit(battle, target)
	if unit == null:
		return []
	if battle.corpse(unit.id) == unit:
		var anchor := battle.return_anchor(unit)
		if anchor == Reachability.NO_ANCHOR:
			return []
		return Footprint.cells(anchor, unit.size())
	return unit.cells()


func validate(stats: StatRegistry, tags: TagRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	if range < -1:
		errors.append("targeting range must be -1 (unlimited) or at least 0, not %d" % range)
	if filter == null:
		errors.append("unit targeting needs a filter")
	else:
		errors.append_array(filter.validate(stats, tags))
	return errors


## The living unit with the target's id; else, with `allow_corpses`, its corpse; else null.
func _target_unit(battle: BattleState, target: AbilityTarget) -> BattleUnit:
	if target == null or not target.is_unit():
		return null
	var unit := battle.unit(target.unit_id)
	if unit == null and allow_corpses:
		unit = battle.corpse(target.unit_id)
	return unit
