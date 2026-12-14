class_name ObjectiveStartStep
extends BattleStartStep
## Objectives at battle start (objectives-and-victory.md §3.1, §3.3): every starting unit captures the sites under
## it, by ascending unit id; then every side is dealt its hand of secondaries, by ascending side (after the
## captures, so no side is dealt a site it starts on). Nothing in a battle without objective play.

var _service: ObjectiveService


func _init(service: ObjectiveService) -> void:
	_service = service


func run(state: BattleState) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	for unit in state.sorted_units():
		events.append_array(_service.capture_under(state, unit))
	events.append_array(_service.deal_all(state))
	return events
