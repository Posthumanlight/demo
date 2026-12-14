class_name BattleStartStep
extends RefCounted
## One piece of battle-start processing, run by TurnSequencer in registration order after battle_started
## and before the first victory check and round 1 (e.g. objectives that score at the start).


## Returns the events it caused.
func run(_state: BattleState) -> Array[BattleEvent]:
	push_error("%s must override run()" % get_script().resource_path)
	assert(false)
	return []
