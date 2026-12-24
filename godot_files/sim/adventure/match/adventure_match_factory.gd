class_name AdventureMatchFactory
extends RefCounted
## Sets up a match on an adventure map (docs/strategic design/heroes.md §4).


## SimResult with the AdventureState of the first morning. Expects a map that passes AdventureMapValidator.
static func new_state(map: AdventureMapDef, rules: AdventureRules) -> SimResult:
	var regions := StartPlaces.regions(map)
	if regions.is_empty():
		return SimResult.fail(PackedStringArray(["the map has no start positions"]))
	var state := AdventureState.new(AdventureMapIndex.of(map, rules))
	var cells := StartPlaces.cells(map, rules)
	for i in regions.size():
		var player := map.regions[regions[i]].start_slot
		state.add_player(AdventurePlayer.create(player, rules.match_start.resources))
		state.add_hero(player, rules.hero(rules.match_start.hero_for(player)), cells[i])
		state.set_owner(StartPlaces.node(map, rules, regions[i]).id, player)
	return SimResult.ok(state)
