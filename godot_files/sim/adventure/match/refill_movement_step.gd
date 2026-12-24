class_name RefillMovementStep
extends DayEndStep
## Every hero can walk a whole day again. Players see it by the new day itself, so there is no event.


func run(state: AdventureState) -> Array[AdventureEvent]:
	for hero in state.sorted_heroes():
		hero.moves = hero.max_moves()
	return []
