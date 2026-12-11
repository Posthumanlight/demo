class_name LastAllianceStanding
extends VictoryCondition
## The only alliance with living units wins; if nobody is left, it is a draw
## (docs/design/objectives-and-victory.md §1).


func evaluate(state: BattleState) -> BattleOutcome:
	var sides := PackedInt32Array()
	for unit in state.sorted_units():
		if not sides.has(unit.side):
			sides.append(unit.side)
	sides.sort()
	if sides.is_empty():
		return BattleOutcome.new(sides, BattleOutcome.REASON_LAST_ALLIANCE)
	for a in sides:
		for b in sides:
			if state.relations.is_hostile(a, b):
				return null
	return BattleOutcome.new(sides, BattleOutcome.REASON_LAST_ALLIANCE)
