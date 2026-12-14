class_name BattleOutcome
extends RefCounted
## How a battle ended (docs/design/objectives-and-victory.md §1). Stored in BattleState.outcome.

const REASON_LAST_ALLIANCE := &"last_alliance_standing"
const REASON_VP_CAP := &"vp_cap"
const REASON_ROUND_LIMIT := &"round_limit"

## The winning alliance's sides, ascending; empty for a draw.
var winner_sides := PackedInt32Array()
var reason: StringName


func _init(p_winner_sides: PackedInt32Array, p_reason: StringName) -> void:
	winner_sides = p_winner_sides.duplicate()
	winner_sides.sort()
	reason = p_reason


func is_draw() -> bool:
	return winner_sides.is_empty()
