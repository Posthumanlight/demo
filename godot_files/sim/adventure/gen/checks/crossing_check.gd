class_name CrossingCheck
extends WorldCheck
## Every connection of the template has its crossings, and no army gets past the guard of one without a fight.


func problems(map: AdventureMapDef, _metrics: WorldMetrics, template: WorldTemplate,
		rules: AdventureRules) -> PackedStringArray:
	var out := PackedStringArray()
	for connection in template.connections:
		var found := 0
		for link in map.links:
			var a := map.territories[link.a].region
			var b := map.territories[link.b].region
			if link.is_crossing() and mini(a, b) == mini(connection.from, connection.to) \
					and maxi(a, b) == maxi(connection.from, connection.to):
				found += 1
		if found != connection.crossings:
			out.append("regions '%s' and '%s' have %d crossings, expected %d" % [template.regions[connection.from].id,
					template.regions[connection.to].id, found, connection.crossings])
	# Where armies can go without a fight, two territories joined by a guarded crossing don't touch.
	var contacts := AdventureMapGraph.contacts(map.size,
			AdventureMapGraph.walkable_owner(map, AdventureTravel.enter_costs(map, rules, map.guards)))
	for link in map.links:
		if link.guard_id != 0 and contacts.has(Vector2i(link.a, link.b)):
			out.append("the guard of the crossing %s-%s can be passed"
					% [AdventureMapAscii.territory_name(link.a), AdventureMapAscii.territory_name(link.b)])
	return out
