class_name OrderInterruptedEvent
extends BattleEvent
## A later stage of an accepted order became illegal while the order resolved, so the order stopped there
## (attacks-and-damage.md §1.1): e.g. a move-then-attack whose attacker died on a mine. The stages before it
## stand, and the order's full turn cost is still paid.

const TYPE := &"order_interrupted"

var unit_id: int
## The type of the stage that was not made (e.g. &"attack").
var stage_type: StringName
## Why: the OrderResult code and message of the failed re-check.
var code: int
var reason: String


func _init(p_unit_id: int, p_stage_type: StringName, p_code: int, p_reason: String) -> void:
	unit_id = p_unit_id
	stage_type = p_stage_type
	code = p_code
	reason = p_reason


static func from_dict(d: Dictionary) -> OrderInterruptedEvent:
	return OrderInterruptedEvent.new(int(d["unit"]), StringName(str(d["stage"])), int(d["code"]), str(d["reason"]))


func event_type() -> StringName:
	return TYPE


func source_unit_id() -> int:
	return unit_id


func _payload() -> Dictionary:
	return {"unit": unit_id, "stage": String(stage_type), "code": code, "reason": reason}
