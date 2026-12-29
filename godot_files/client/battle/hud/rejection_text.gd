class_name RejectionText
extends RefCounted
## The player's short wording for a refused target, shown in the pointer tooltip (docs/design/combat-ui.md §4.4).
## The sim's messages are developer wording ("no line of sight to unit 3"); they stay in the debug status text.
## Keyed by OrderResult.Code, so the text never depends on the sim's message.

## A code with no wording of its own.
const FALLBACK := "Can't do that"
## An attack that could move first found no cell to attack from (AttackPlanner searched the reachable cells).
const NO_ATTACK_POSITION := "Can't reach an attack position"
## Turn 0: the tapped cell is not one the selected unit can be deployed to.
const CANT_DEPLOY := "Can't deploy there"

const _TEXTS := {
	OrderResult.Code.UNKNOWN_TARGET: "Not a valid target",
	OrderResult.Code.INVALID_TARGET: "Not a valid target",
	OrderResult.Code.NOT_HOSTILE: "Not an enemy",
	OrderResult.Code.OUT_OF_RANGE: "Out of range",
	OrderResult.Code.NO_LINE_OF_SIGHT: "No line of sight",
	# A pool cost: energy for a unit, Tactics Points for a commander.
	OrderResult.Code.NOT_ENOUGH_RESOURCE: "Can't pay the cost",
	OrderResult.Code.ON_COOLDOWN: "On cooldown",
	OrderResult.Code.ACTION_USED: "Already acted this turn",
	OrderResult.Code.MOVE_USED: "Already moved this turn",
	OrderResult.Code.NOT_ACTIVE_UNIT: "Not this unit's turn",
	OrderResult.Code.NO_FREE_SPACE: "No room to place it",
	OrderResult.Code.BATTLE_OVER: "The battle is over",
	OrderResult.Code.OUTSIDE_DEPLOY_ZONE: CANT_DEPLOY,
	OrderResult.Code.NOT_YOUR_HERO: "Not your hero",
	OrderResult.Code.NOT_YOUR_TURN: "Not your turn",
	OrderResult.Code.TILE_TAKEN: "Another hero stands there",
	OrderResult.Code.NOT_THERE: "The hero isn't there",
	OrderResult.Code.NOT_ON_OFFER: "Not on offer",
	OrderResult.Code.ARMY_FULL: "No room in the army",
}


static func for_code(code: OrderResult.Code) -> String:
	return _TEXTS.get(code, FALLBACK)


static func for_result(result: OrderResult) -> String:
	return for_code(result.code)


## A failed AttackPlanner plan. When the attacker `could_move`, an out-of-range or line-of-sight failure means no
## reachable cell works (the plan keeps the in-place code), so it says so; otherwise the code's own text.
static func for_attack_plan(plan: AttackPlanner.Plan, could_move: bool) -> String:
	if could_move and plan.code in [OrderResult.Code.OUT_OF_RANGE, OrderResult.Code.NO_LINE_OF_SIGHT]:
		return NO_ATTACK_POSITION
	return for_code(plan.code)
