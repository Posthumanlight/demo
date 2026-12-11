class_name VictoryCondition
extends RefCounted
## One way a battle can end (docs/design/objectives-and-victory.md §1). New endings (VP cap, round limit,
## retreat) are new subclasses registered on VictoryRules.


## The outcome if this condition has decided the battle, otherwise null.
func evaluate(_state: BattleState) -> BattleOutcome:
	push_error("%s must override evaluate()" % get_script().resource_path)
	assert(false)
	return null
