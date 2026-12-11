class_name BattleEndedEvent
extends BattleEvent
## The battle is over (conditions-and-events.md §3 `battle_ended`). Empty winners = a draw.

const TYPE := &"battle_ended"

var winner_sides := PackedInt32Array()
var reason: StringName


func _init(p_winner_sides: PackedInt32Array, p_reason: StringName) -> void:
	winner_sides = p_winner_sides.duplicate()
	reason = p_reason


static func from_dict(d: Dictionary) -> BattleEndedEvent:
	var sides := PackedInt32Array()
	for side in d["winners"]:
		sides.append(int(side))
	return BattleEndedEvent.new(sides, StringName(d["reason"]))


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"winners": Array(winner_sides), "reason": String(reason)}
