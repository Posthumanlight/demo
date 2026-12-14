class_name MissionCompletedEvent
extends BattleEvent
## A side completed one of its secondary missions (objectives-and-victory.md §3.3). Follows the mission's
## victory_points_scored; the mission has left the hand, and a replacement (mission_dealt) follows if there is
## a candidate. Fired only by ObjectiveService.

const TYPE := &"mission_completed"

var side: int
var mission_id: int


func _init(p_side: int, p_mission_id: int) -> void:
	side = p_side
	mission_id = p_mission_id


static func from_dict(d: Dictionary) -> MissionCompletedEvent:
	return new(int(d["side"]), int(d["mission_id"]))


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"side": side, "mission_id": mission_id}
