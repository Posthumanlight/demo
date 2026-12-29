class_name NewWeekStep
extends DayEndStep
## The day after is the first of a week: the mercenary camps have a new offer, as many as ever (docs/strategic design/armies.md
## §2). Players see it when they come by, so there is no event.


func run(state: AdventureState) -> Array[AdventureEvent]:
	if state.days_to_new_week() == 1:
		state.clear_hired()
	return []
