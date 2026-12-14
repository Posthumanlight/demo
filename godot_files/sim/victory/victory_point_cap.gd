class_name VictoryPointCap
extends VictoryCondition
## The alliance with the most VP wins once it is at or above the scenario's cap; a tie for the highest total
## among those at or above the cap plays on. Only alliances with a side still in the battle count (an alliance
## out of the battle can't win on VP). Off when the cap is 0 (docs/design/objectives-and-victory.md §1).


func evaluate(state: BattleState) -> BattleOutcome:
	var cap := state.objectives.vp_cap()
	if cap <= 0:
		return null
	var top := state.objectives.top_alliances(state.relations, state.sides_in_battle(), cap)
	if top.size() != 1:  # nobody at the cap, or a tie at the top: play on
		return null
	return BattleOutcome.new(top[0]["sides"], BattleOutcome.REASON_VP_CAP)
