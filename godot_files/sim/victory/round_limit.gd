class_name RoundLimit
extends VictoryCondition
## When the last round ends (after its scoring), the alliance with the most VP wins; equal top totals are a
## draw. Only alliances with a side still in the battle count (an alliance out of the battle can't win on VP).
## Off when the limit is 0 (docs/design/objectives-and-victory.md §1).


func evaluate(state: BattleState) -> BattleOutcome:
	var limit := state.objectives.round_limit()
	if limit <= 0 or not state.turns.round_over or state.turns.round_number < limit:
		return null
	var top := state.objectives.top_alliances(state.relations, state.sides_in_battle())
	if top.size() != 1:  # a tie at the top (or nobody left, which LastAllianceStanding decides first): a draw
		return BattleOutcome.new(PackedInt32Array(), BattleOutcome.REASON_ROUND_LIMIT)
	return BattleOutcome.new(top[0]["sides"], BattleOutcome.REASON_ROUND_LIMIT)
