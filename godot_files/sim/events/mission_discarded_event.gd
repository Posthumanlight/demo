class_name MissionDiscardedEvent
extends BattleEvent
## A secondary mission left a side's hand at round end because it can no longer be completed (no living hostile
## stack of its type or tag is left; objectives-and-victory.md §3.3). The round-end refill follows. Fired only
## by ObjectiveService.

const TYPE := &"mission_discarded"

var side: int
var mission_id: int


func _init(p_side: int, p_mission_id: int) -> void:
	side = p_side
	mission_id = p_mission_id


static func from_dict(d: Dictionary) -> MissionDiscardedEvent:
	return new(int(d["side"]), int(d["mission_id"]))


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"side": side, "mission_id": mission_id}
