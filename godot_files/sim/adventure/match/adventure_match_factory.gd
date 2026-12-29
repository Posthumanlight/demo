class_name AdventureMatchFactory
extends RefCounted
## Sets up a match on an adventure map (docs/strategic design/heroes.md §6).


## SimResult with the AdventureState of the first morning. Expects a map that passes AdventureMapValidator. `match_seed`: what is
## left to chance differs between two matches on the same map (AdventureState.random_for).
static func new_state(map: AdventureMapDef, rules: AdventureRules, match_seed := 0) -> SimResult:
	var regions := StartPlaces.regions(map)
	if regions.is_empty():
		return SimResult.fail(PackedStringArray(["the map has no start positions"]))
	var state := AdventureState.new(AdventureMapIndex.of(map, rules))
	state.seed = match_seed
	var cells := StartPlaces.cells(map, rules)
	for i in regions.size():
		var player := map.regions[regions[i]].start_slot
		state.add_player(AdventurePlayer.create(player, rules.match_start.resources))
		state.add_hero(player, rules.hero(rules.match_start.hero_for(player)), cells[i])
		state.set_owner(StartPlaces.node(map, rules, regions[i]).id, player)
	return SimResult.ok(state)
