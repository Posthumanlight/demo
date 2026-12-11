class_name VictoryRules
extends RefCounted
## The registered ways a battle can end, checked in registration order: the first decided outcome wins.


var _conditions: Array[VictoryCondition] = []


func register(condition: VictoryCondition) -> VictoryRules:
	_conditions.append(condition)
	return self


## The outcome if any condition has decided the battle, otherwise null.
func evaluate(state: BattleState) -> BattleOutcome:
	for condition in _conditions:
		var outcome := condition.evaluate(state)
		if outcome != null:
			return outcome
	return null
