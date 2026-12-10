class_name AttackTargeting
extends RefCounted
## The one legality check for attacks (docs/design/attacks-and-damage.md §1–§3). The order handler,
## the client's highlights and preview, the attack planner and the AI all use it.

const Code = OrderResult.Code


## Can `attacker`, standing at `from_anchor` (its real anchor by default, or a hypothetical one),
## hit `target` with `profile`? Checks, in order: the target exists and is alive, isn't the attacker,
## is hostile, is within range (footprint distance), and is in line of sight if the attack needs it.
static func check(state: BattleState, attacker: BattleUnit, target: BattleUnit, profile: AttackProfile,
		from_anchor: Vector2i = Reachability.NO_ANCHOR) -> OrderResult:
	var anchor := attacker.anchor if from_anchor == Reachability.NO_ANCHOR else from_anchor
	if target == null or target.is_dead() or state.unit(target.id) != target:
		return OrderResult.fail(Code.UNKNOWN_TARGET, "the target is not a living unit")
	if target.id == attacker.id:
		return OrderResult.fail(Code.INVALID_TARGET, "a unit cannot attack itself")
	if not state.relations.is_hostile(attacker.side, target.side):
		return OrderResult.fail(Code.NOT_HOSTILE, "unit %d is not hostile to unit %d" % [target.id, attacker.id])
	var distance := Footprint.distance(anchor, attacker.size(), target.anchor, target.size())
	if distance > profile.reach:
		return OrderResult.fail(Code.OUT_OF_RANGE, "unit %d is %d tiles away; range is %d" % [target.id, distance, profile.reach])
	if profile.requires_line_of_sight and not LineOfSight.has_line(state, attacker, anchor, target):
		return OrderResult.fail(Code.NO_LINE_OF_SIGHT, "no line of sight to unit %d" % target.id)
	return OrderResult.ok()


## Ids of the units `attacker` can hit with its basic attack from where it stands, in id order.
static func targets_for(state: BattleState, attacker: BattleUnit) -> Array[int]:
	var profile := BasicAttack.profile_for(attacker)
	var out: Array[int] = []
	for unit in state.sorted_units():
		if check(state, attacker, unit, profile).is_ok():
			out.append(unit.id)
	return out
