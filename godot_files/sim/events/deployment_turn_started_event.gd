class_name DeploymentTurnStartedEvent
extends BattleEvent
## It is this side's turn to deploy (docs/design/deployment.md).

const TYPE := &"deployment_turn_started"

var side: int


func _init(p_side: int) -> void:
	side = p_side


static func from_dict(d: Dictionary) -> DeploymentTurnStartedEvent:
	return new(int(d["side"]))


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"side": side}
