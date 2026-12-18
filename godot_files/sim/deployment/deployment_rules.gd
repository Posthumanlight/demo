class_name DeploymentRules
extends RefCounted
## The one definition of a legal redeploy (docs/design/deployment.md): the order handlers, the client's
## highlights and the sandbox's random add all use it. Statics only.
## A redeploy is legal when its side is deploying now and the unit's whole footprint at the new anchor lies inside
## the side's zone, in bounds, on passable ground and free of other units (its own cells count as free).

const Code = OrderResult.Code


## OK if `side` is the side deploying now.
static func check_side(state: BattleState, side: int) -> OrderResult:
	if not state.deployment.is_open():
		return OrderResult.fail(Code.NOT_DEPLOYING, "no side is deploying")
	if side != state.deployment.current_side():
		return OrderResult.fail(Code.NOT_DEPLOYING_SIDE,
			"side %d is not deploying (side %d is)" % [side, state.deployment.current_side()])
	return OrderResult.ok()


static func check_redeploy(state: BattleState, unit_id: int, anchor: Vector2i) -> OrderResult:
	var unit := state.unit(unit_id)
	if unit == null:
		return OrderResult.fail(Code.UNKNOWN_UNIT, "no unit %d" % unit_id)
	var side_check := check_side(state, unit.side)
	if not side_check.is_ok():
		return side_check
	var zone := state.deployment.zone_for(unit.side)
	if zone == null or not zone.contains_footprint(anchor, unit.size()):
		return OrderResult.fail(Code.OUTSIDE_DEPLOY_ZONE, "%s would leave its deploy zone" % unit.display_name())
	if not state.can_place(anchor, unit.size(), unit.id):
		return OrderResult.fail(Code.BLOCKED, "%s can't stand at %s" % [unit.display_name(), anchor])
	return OrderResult.ok()


## Every anchor where a `size`×`size` footprint of `side` could stand in its zone (ignoring unit `ignore_id`'s own
## cells), row-major (y, then x). Works whether or not the phase is open.
static func legal_anchors(state: BattleState, side: int, size: int, ignore_id: int = -1) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var zone := state.deployment.zone_for(side)
	if zone == null:
		return out
	var candidates: Array[Vector2i] = zone.cells.duplicate()
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for anchor in candidates:
		if zone.contains_footprint(anchor, size) and state.can_place(anchor, size, ignore_id):
			out.append(anchor)
	return out


## Where a tap on `cell` puts `unit`: `cell` itself if that anchor is legal, else the first legal anchor
## (row-major) whose footprint covers `cell`; Reachability.NO_ANCHOR if none does.
static func anchor_covering(state: BattleState, unit: BattleUnit, cell: Vector2i) -> Vector2i:
	var anchors := legal_anchors(state, unit.side, unit.size(), unit.id)
	if anchors.has(cell):
		return cell
	for anchor in anchors:
		if Footprint.contains(anchor, unit.size(), cell):
			return anchor
	return Reachability.NO_ANCHOR
