class_name EndTurnOrder
extends BattleOrder
## The active unit ends its turn; unused movement and action are lost
## (docs/design/turn-order-and-actions.md §3).

const TYPE := &"end_turn"

var unit_id: int


func _init(p_unit_id: int) -> void:
	unit_id = p_unit_id


static func from_dict(d: Dictionary) -> EndTurnOrder:
	return EndTurnOrder.new(int(d["unit"]))


func actor_id() -> int:
	return unit_id


func order_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"unit": unit_id}
