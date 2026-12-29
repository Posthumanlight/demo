class_name VisitService
extends RefCounted
## What heroes do at the things on the map (docs/strategic design/items-and-map-sites.md §4): the one place that claims
## sites, runs visit effects and removes pickups.


## A hero entered a tile. `walk_ended`: it stays there; windows open only then.
func arrive(state: AdventureState, hero: AdventureHero, walk_ended: bool) -> Array[AdventureEvent]:
	var events: Array[AdventureEvent] = []
	for id in state.index.visited_at(hero.cell):
		if state.is_taken(id):
			continue
		var visit := VisitContext.new(state, hero, id, walk_ended)
		if visit.def.is_claimable() and state.owner_of(id) != hero.player:
			visit.events.append(SiteClaimedEvent.new(hero.id, id, hero.player, state.owner_of(id)))
			state.set_owner(id, hero.player)
		var once := visit.def.visit_limit == MapObjectDef.VisitLimit.ONCE_PER_HERO
		for effect in visit.def.on_visit:
			# Nothing works twice for the same hero, but its window can always be seen.
			if not once or not hero.has_visited(id) or effect.window(visit.def) != &"":
				effect.apply(visit)
		if once:
			hero.note_visit(id)
		if visit.def.visit_limit == MapObjectDef.VisitLimit.CONSUMED \
				and visit.def.on_visit.all(func(effect: VisitEffect) -> bool: return effect.uses_up()):
			visit.use_up()
		events.append_array(visit.events)
	return events
