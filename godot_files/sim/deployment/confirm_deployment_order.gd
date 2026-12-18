class_name ConfirmDeploymentOrder
extends BattleOrder
## The deploying side is Ready (docs/design/deployment.md): the next side deploys, or the battle starts.
## It belongs to a side, not an actor, so actor_id() is TurnState.NO_ACTOR.

const TYPE := &"confirm_deployment"

var side: int


func _init(p_side: int) -> void:
	side = p_side


static func from_dict(d: Dictionary) -> ConfirmDeploymentOrder:
	return new(int(d["side"]))


func actor_id() -> int:
	return TurnState.NO_ACTOR


func order_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"side": side}
