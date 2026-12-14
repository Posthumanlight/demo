class_name RoundEndStep
extends RefCounted
## One piece of end-of-round processing, run by TurnSequencer in registration order after round_ended
## (state.turns.round_over is true) and before the victory check and the next round.


## Returns the events it caused.
func run(_state: BattleState) -> Array[BattleEvent]:
	push_error("%s must override run()" % get_script().resource_path)
	assert(false)
	return []
