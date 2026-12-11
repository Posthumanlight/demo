class_name UnitTargeting
extends AbilityTargeting
## Aims at one unit (or, with `allow_corpses`, a destroyed stack) that passes `filter` (abilities.md §5).
## Commanders ignore range and line of sight (commanders-in-battle.md §4). Unit users measure range with
## Footprint.distance and line of sight with LineOfSight, like attacks (attacks-and-damage.md §2–§3).
## Corpse targets arrive with Resurrect; until then only living units are targets.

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
	var unit := battle.unit(target.unit_id)
	if unit == null:
		return OrderResult.fail(Code.UNKNOWN_TARGET, "unit %d is not a living unit" % target.unit_id)
	if not filter.accepts(battle, actor, unit):
		return OrderResult.fail(Code.INVALID_TARGET, "unit %d is not a valid target for this ability" % unit.id)
	if actor.is_commander():
		return OrderResult.ok()
	var user_unit := actor as BattleUnit
	if range >= 0:
		var distance := Footprint.distance(user_unit.anchor, user_unit.size(), unit.anchor, unit.size())
		if distance > range:
			return OrderResult.fail(Code.OUT_OF_RANGE, "unit %d is %d tiles away; range is %d" % [unit.id, distance, range])
	if requires_line_of_sight and not LineOfSight.has_line(battle, user_unit, user_unit.anchor, unit):
		return OrderResult.fail(Code.NO_LINE_OF_SIGHT, "no line of sight to unit %d" % unit.id)
	return OrderResult.ok()


## Just the target.
func affected(state: RefCounted, _user: RefCounted, target: AbilityTarget) -> Array:
	var unit := _living_target(state as BattleState, target)
	return [] if unit == null else [unit]


func area_cells(state: RefCounted, _user: RefCounted, target: AbilityTarget) -> Array[Vector2i]:
	var unit := _living_target(state as BattleState, target)
	if unit == null:
		return []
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


static func _living_target(battle: BattleState, target: AbilityTarget) -> BattleUnit:
	if target == null or not target.is_unit():
		return null
	return battle.unit(target.unit_id)
