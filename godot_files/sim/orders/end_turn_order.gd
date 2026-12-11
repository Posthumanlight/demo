class_name EndTurnOrder
extends BattleOrder
## The active actor (a unit or a commander) ends its turn; unused movement and action are lost
## (docs/design/turn-order-and-actions.md §3).

const TYPE := &"end_turn"

var actor: int


func _init(p_actor: int) -> void:
	actor = p_actor


static func from_dict(d: Dictionary) -> EndTurnOrder:
	return EndTurnOrder.new(int(d["actor"]))


func actor_id() -> int:
	return actor


func order_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"actor": actor}
