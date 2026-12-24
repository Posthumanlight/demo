class_name HeroContact
extends ContactRule
## An army defends the whole territory it stands in: entering the territory of another player's hero is contact, wherever the
## two are in it. Moving on inside a shared territory is not. There is no battle between players yet, so meeting has no result.


func met(state: AdventureState, hero: AdventureHero, from: Vector2i, to: Vector2i) -> PackedInt32Array:
	var out := PackedInt32Array()
	var entered := state.map.territory_at(to)
	if entered == state.map.territory_at(from):
		return out
	for other in state.sorted_heroes():
		if other.player != hero.player and state.map.territory_at(other.cell) == entered:
			out.append(other.id)
	return out


func resolve(state: AdventureState, hero: AdventureHero, ids: PackedInt32Array) -> Array[AdventureEvent]:
	var events: Array[AdventureEvent] = []
	for id in ids:
		events.append(HeroesMetEvent.new(hero.id, id, state.map.territory_at(state.hero(id).cell)))
	return events


func allows_visit() -> bool:
	return false
