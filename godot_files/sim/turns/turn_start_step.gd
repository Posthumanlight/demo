class_name TurnStartStep
extends RefCounted
## One piece of start-of-turn processing (docs/design/turn-order-and-actions.md §2), run by TurnSequencer
## in registration order. Effect durations, cooldowns and turn_started triggers become further steps.


## Runs for the actor whose turn just started; returns the events it caused.
func run(_state: BattleState, _unit: BattleUnit) -> Array[BattleEvent]:
	push_error("%s must override run()" % get_script().resource_path)
	assert(false)
	return []
