class_name VictoryPointsScoredEvent
extends BattleEvent
## A side scored victory points from one of its missions (objectives-and-victory.md §2). `objective_id` is the
## mission's objective, `mission_id` the mission; `side_total` and `alliance_total` are the side's and its
## alliance's VP after this scoring. Fired only by ObjectiveService.score.

const TYPE := &"victory_points_scored"

var side: int
var amount: int
var objective_id: StringName
var mission_id: int
var side_total: int
var alliance_total: int


func _init(p_side: int, p_amount: int, p_objective_id: StringName, p_mission_id: int, p_side_total: int,
		p_alliance_total: int) -> void:
	side = p_side
	amount = p_amount
	objective_id = p_objective_id
	mission_id = p_mission_id
	side_total = p_side_total
	alliance_total = p_alliance_total


static func from_dict(d: Dictionary) -> VictoryPointsScoredEvent:
	return new(int(d["side"]), int(d["amount"]), StringName(String(d["objective"])), int(d["mission"]),
		int(d["side_total"]), int(d["alliance_total"]))


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"side": side, "amount": amount, "objective": String(objective_id), "mission": mission_id,
		"side_total": side_total, "alliance_total": alliance_total}
