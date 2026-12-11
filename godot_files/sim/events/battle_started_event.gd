class_name BattleStartedEvent
extends BattleEvent
## The battle began (conditions-and-events.md §3 `battle_started`). Round 1 follows.

const TYPE := &"battle_started"


static func from_dict(_d: Dictionary) -> BattleStartedEvent:
	return BattleStartedEvent.new()


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {}
