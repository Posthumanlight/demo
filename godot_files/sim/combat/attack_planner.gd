class_name AttackPlanner
extends RefCounted
## Finds how a unit can attack a target this turn: in place, or after moving to the cheapest spot it
## can attack from. Used by the client ("tap an enemy" = move there, then attack) and later by the AI.
## The result is advice only: the client submits it as one attack order with a path (order()), which the
## server validates whole as usual (attacks-and-damage.md §1.1).


class Plan:
	var ok := false
	## Anchors to move through first (excluding the start); empty = attack from where it stands.
	var path: Array[Vector2i] = []
	## Where the attack is made from: the path's end, or the attacker's anchor. Previews use it.
	var anchor := Reachability.NO_ANCHOR
	var code: OrderResult.Code = OrderResult.Code.OK
	var message := ""

	## The single order carrying out this plan.
	func order(attacker_id: int, target_id: int) -> AttackOrder:
		return AttackOrder.new(attacker_id, target_id, path)


## The cheapest way to attack `target` with the basic attack. Ties between equally cheap stops go to
## the first anchor in row-major order. With `may_move` false (the unit already moved this turn), only
## an attack from where it stands is considered.
static func plan(state: BattleState, pathfinder: Pathfinder, attacker: BattleUnit, target: BattleUnit,
		may_move: bool = true) -> Plan:
	var profile := BasicAttack.profile_for(attacker)
	var result := Plan.new()
	var in_place := AttackTargeting.check(state, attacker, target, profile)
	if in_place.is_ok():
		result.ok = true
		result.anchor = attacker.anchor
		return result
	if not may_move or in_place.code in [OrderResult.Code.UNKNOWN_TARGET, OrderResult.Code.INVALID_TARGET,
			OrderResult.Code.NOT_HOSTILE]:
		return _failed(result, in_place.code, in_place.message)

	var reach := pathfinder.reachable(state, attacker)
	var best := Reachability.NO_ANCHOR
	var best_cost := -1
	for anchor in reach.stoppable_anchors():
		var cost := reach.cost_to(anchor)
		if best_cost != -1 and cost >= best_cost:
			continue
		if AttackTargeting.check(state, attacker, target, profile, anchor).is_ok():
			best = anchor
			best_cost = cost
	if best == Reachability.NO_ANCHOR:
		return _failed(result, in_place.code, "unit %d cannot reach a position to attack unit %d from" % [attacker.id, target.id])
	result.ok = true
	result.path = reach.path_to(best)
	result.anchor = best
	return result


static func _failed(result: Plan, code: OrderResult.Code, message: String) -> Plan:
	result.ok = false
	result.code = code
	result.message = message
	return result
