class_name MissionDealtEvent
extends BattleEvent
## A secondary mission joined a side's hand (objectives-and-victory.md §3.3): dealt at battle start, as the
## replacement of a completed mission, or by the round-end refill. `mission` is Mission.to_dict() (JSON-safe:
## id, def, side, params). Fired only by ObjectiveService.deal.

const TYPE := &"mission_dealt"

var side: int
var mission: Dictionary


func _init(p_side: int, p_mission: Dictionary) -> void:
	side = p_side
	mission = p_mission.duplicate(true)


## Mission.from_dict restores the ints that JSON turned into floats.
static func from_dict(d: Dictionary) -> MissionDealtEvent:
	return new(int(d["side"]), Mission.from_dict(d["mission"]).to_dict())


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"side": side, "mission": mission.duplicate(true)}
