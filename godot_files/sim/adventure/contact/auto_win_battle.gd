class_name AutoWinBattle
extends NeutralBattle
## Stand-in until battles are connected to the map: the hero always wins and loses nothing.


func fight(state: AdventureState, hero: AdventureHero, guard: AdventureGuard) -> Array[AdventureEvent]:
	state.beat(guard.id)
	return [GuardBeatenEvent.new(hero.id, guard.id)]
