class_name ObjectiveRoundEndStep
extends RoundEndStep
## Objectives at the end of a round (objectives-and-victory.md §3.2, §3.3), after round_ended and before the
## victory check: every primary scores its round-end VP ("Take and hold"), by ascending side; then impossible
## secondaries are discarded and every hand is refilled. Nothing in a battle without objective play.

var _service: ObjectiveService


func _init(service: ObjectiveService) -> void:
	_service = service


func run(state: BattleState) -> Array[BattleEvent]:
	var events := _service.on_round_end(state)
	events.append_array(_service.refresh_hands(state))
	return events
