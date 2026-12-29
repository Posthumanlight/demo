class_name AdventureMapValidator
extends RefCounted
## The rules every adventure map must follow, generated or hand-made (adventure-map.md §4-§5). Reads only the finished
## map. Problems that make later checks meaningless end the validation early, so one mistake gives one message.


## Every problem found; empty = the map can be played.
static func validate(map: AdventureMapDef, rules: AdventureRules) -> PackedStringArray:
	var errors := _layer_errors(map)
	if map.territories.is_empty():
		errors.append("the map has no territories")
	if errors.is_empty():
		errors = _content_errors(map, rules)
	if not errors.is_empty():
		return errors
	var costs := AdventureTravel.enter_costs(map, rules)
	var owner := AdventureMapGraph.walkable_owner(map, costs)
	var contacts := AdventureMapGraph.contacts(map.size, owner)
	errors.append_array(_id_errors(map))
	errors.append_array(_region_errors(map))
	errors.append_array(_tile_errors(map, rules))
	errors.append_array(_object_errors(map, rules, costs))
	errors.append_array(_node_errors(map, rules))
	errors.append_array(_guard_errors(map, costs))
	errors.append_array(_link_errors(map, contacts, owner))
	if errors.is_empty():
		errors.append_array(_split_errors(map, rules, owner))
		errors.append_array(_reach_errors(map, contacts))
	return errors


static func _layer_errors(map: AdventureMapDef) -> PackedStringArray:
	var errors := PackedStringArray()
	var tiles := map.size.x * map.size.y
	for layer: Array in [["terrain", map.terrain.size()], ["territory", map.territory.size()]]:
		if layer[1] != tiles:
			errors.append("%s layer: %d tiles, expected %d" % [layer[0], layer[1], tiles])
	return errors


## Everything the map names must exist; ids in a saved map outlive the content they name.
static func _content_errors(map: AdventureMapDef, rules: AdventureRules) -> PackedStringArray:
	var errors := PackedStringArray()
	for id in map.terrain_ids:
		if rules.terrain(id) == null:
			errors.append("unknown terrain '%s'" % id)
	for region in map.regions:
		if rules.theme(region.theme) == null:
			errors.append("region '%s': unknown theme '%s'" % [region.id, region.theme])
		if rules.content(region.content) == null:
			errors.append("region '%s': unknown content profile '%s'" % [region.id, region.content])
	for item in map.objects:
		if rules.object_def(item.def_id) == null:
			errors.append("object %d: unknown object '%s'" % [item.id, item.def_id])
	for guard in map.guards:
		for stack in guard.stacks:
			if rules.unit(stack.unit_id) == null:
				errors.append("guard %d: unknown unit '%s'" % [guard.id, stack.unit_id])
		if guard.stacks.size() > ArmyStack.MAX_STACKS:
			errors.append("guard %d: %d stacks, at most %d" % [guard.id, guard.stacks.size(), ArmyStack.MAX_STACKS])
	return errors


static func _id_errors(map: AdventureMapDef) -> PackedStringArray:
	var errors := PackedStringArray()
	var used: Dictionary[int, bool] = {}
	for items: Array in [map.objects, map.guards]:
		for item: RefCounted in items:
			var id: int = item.get(&"id")
			if used.has(id):
				errors.append("id %d is used twice" % id)
			used[id] = true
	return errors


static func _region_errors(map: AdventureMapDef) -> PackedStringArray:
	var used: Dictionary[int, bool] = {}
	for part in map.territories:
		used[part.region] = true
	var errors := PackedStringArray()
	var slots := PackedInt32Array()
	var ids: Dictionary[StringName, bool] = {}
	for i in map.regions.size():
		if ids.has(map.regions[i].id):
			errors.append("region id '%s' is used twice" % map.regions[i].id)
		ids[map.regions[i].id] = true
		if not used.has(i):
			errors.append("region '%s' has no territories" % map.regions[i].id)
		if map.regions[i].start_slot > 0:
			slots.append(map.regions[i].start_slot)
	errors.append_array(AdventureRegion.start_slot_errors(slots))
	return errors


## Exactly the passable tiles belong to a territory; the first tile of each kind of mistake is reported.
static func _tile_errors(map: AdventureMapDef, rules: AdventureRules) -> PackedStringArray:
	var passable: Array[bool] = []
	for id in map.terrain_ids:
		passable.append(rules.terrain(id).passable)
	var errors := PackedStringArray()
	var reported: Dictionary[bool, bool] = {}
	for i in map.terrain.size():
		var is_passable := passable[map.terrain[i]]
		var is_owned := map.territory[i] != AdventureMapDef.NO_TERRITORY
		if is_passable == is_owned or reported.has(is_passable):
			continue
		reported[is_passable] = true
		var cell := Vector2i(i % map.size.x, i / map.size.x)
		errors.append("tile %s belongs to no territory" % cell if is_passable
				else "impassable tile %s belongs to territory %s" % [cell, _letter(map.territory[i])])
	return errors


## The first problem of each object.
static func _object_errors(map: AdventureMapDef, rules: AdventureRules, costs: PackedInt32Array) -> PackedStringArray:
	var errors := PackedStringArray()
	var occupied: Dictionary[Vector2i, int] = {}
	for item in map.objects:
		var problem := _object_problem(map, rules, costs, occupied, item)
		if problem != "":
			errors.append("object %d (%s) at %s%s" % [item.id, item.def_id, item.anchor, problem])
		for cell in rules.object_def(item.def_id).footprint(item.anchor):
			occupied[cell] = item.id
	return errors


static func _object_problem(map: AdventureMapDef, rules: AdventureRules, costs: PackedInt32Array,
		occupied: Dictionary[Vector2i, int], item: AdventureObject) -> String:
	var def := rules.object_def(item.def_id)
	for cell in def.footprint(item.anchor):
		if not map.in_bounds(cell):
			return " reaches outside the map"
		if not rules.terrain(map.terrain_id_at(cell)).passable:
			return " covers the impassable tile %s" % cell
		if occupied.has(cell):
			return " overlaps object %d at %s" % [occupied[cell], cell]
		if map.territory_at(cell) != item.territory:
			return " stands on territory %s, not %s" % [_letter(map.territory_at(cell)), _letter(item.territory)]
	var entrance := def.entrance_cell(item.anchor)
	if not map.in_bounds(entrance) or costs[map.index(entrance)] == TileSearch.BLOCKED:
		return ": its visit tile %s is blocked" % entrance
	if map.territory_at(entrance) != item.territory:
		return ": its visit tile %s is in territory %s" % [entrance, _letter(map.territory_at(entrance))]
	return ""


static func _node_errors(map: AdventureMapDef, rules: AdventureRules) -> PackedStringArray:
	var errors := PackedStringArray()
	var nodes: Array[PackedInt32Array] = []
	for i in map.territories.size():
		nodes.append(PackedInt32Array())
	for item in map.objects:
		if rules.object_def(item.def_id).is_node():
			nodes[item.territory].append(item.id)
	for i in nodes.size():
		if nodes[i].size() != 1:
			errors.append("territory %s has %d nodes, expected 1" % [_letter(i), nodes[i].size()])
		elif nodes[i][0] != map.territories[i].node_id:
			errors.append("territory %s: object %d is not its node" % [_letter(i), map.territories[i].node_id])
	return errors


static func _guard_errors(map: AdventureMapDef, costs: PackedInt32Array) -> PackedStringArray:
	var errors := PackedStringArray()
	# Lookup tables here and in _link_errors, not AdventureMapDef.object: a file can hold thousands of each.
	var objects: Dictionary[int, bool] = {}
	for item in map.objects:
		objects[item.id] = true
	var standing: Dictionary[Vector2i, int] = {}
	for guard in map.guards:
		if costs[map.index(guard.cell)] == TileSearch.BLOCKED:
			errors.append("guard %d at %s stands on a blocked tile" % [guard.id, guard.cell])
		if standing.has(guard.cell):
			errors.append("guards %d and %d stand on the same tile %s" % [standing[guard.cell], guard.id, guard.cell])
		standing[guard.cell] = guard.id
		if guard.object_id != 0 and not objects.has(guard.object_id):
			errors.append("guard %d guards object %d, which doesn't exist" % [guard.id, guard.object_id])
	return errors


## The declared links must be exactly the touching pairs, and regions may only meet through crossings.
static func _link_errors(map: AdventureMapDef, contacts: Dictionary[Vector2i, Vector2i],
		owner: PackedByteArray) -> PackedStringArray:
	var errors := PackedStringArray()
	var guards: Dictionary[int, AdventureGuard] = {}
	for guard in map.guards:
		guards[guard.id] = guard
	var declared: Dictionary[Vector2i, bool] = {}
	for link in map.links:
		var pair := Vector2i(link.a, link.b)
		var label := "the link %s-%s" % [_letter(link.a), _letter(link.b)]
		if declared.has(pair):
			errors.append("%s is declared twice" % label)
			continue
		declared[pair] = true
		var same_region := map.territories[link.a].region == map.territories[link.b].region
		if link.is_crossing() and same_region:
			errors.append("%s is a crossing inside one region" % label)
		elif link.is_crossing():
			errors.append_array(_crossing_errors(map, link, owner, guards.get(link.guard_id)))
		elif not same_region:
			errors.append("%s joins two regions without a crossing" % label)
		if link.guard_id != 0 and not guards.has(link.guard_id):
			errors.append("%s names guard %d, which doesn't exist" % [label, link.guard_id])
		if not contacts.has(pair):
			errors.append("territories %s and %s are linked but never touch" % [_letter(link.a), _letter(link.b)])
	var pairs := contacts.keys()
	pairs.sort()
	for pair: Vector2i in pairs:
		if not declared.has(pair):
			errors.append("territories %s and %s touch at %s but are not linked"
					% [_letter(pair.x), _letter(pair.y), contacts[pair]])
	return errors


## A crossing also says where its corridor is: walkable land of both its territories, with the centre in it and the guard
## on the centre. `owner`: the territory of each tile an army can stand on; `guard` null = unguarded.
static func _crossing_errors(map: AdventureMapDef, link: TerritoryLink, owner: PackedByteArray,
		guard: AdventureGuard) -> PackedStringArray:
	var errors := PackedStringArray()
	var a := _letter(link.a)
	var b := _letter(link.b)
	var found: Dictionary[int, bool] = {}
	for cell in link.cells:
		var part := owner[map.index(cell)]
		if part != link.a and part != link.b:
			return PackedStringArray(["the crossing %s-%s: %s is not walkable land of %s or %s" % [a, b, cell, a, b]])
		found[part] = true
	for part: int in [link.a, link.b]:
		if not found.has(part):
			errors.append("the crossing %s-%s has no tiles in %s" % [a, b, _letter(part)])
	if not link.cells.has(link.centre):
		errors.append("the crossing %s-%s: its centre %s is not one of its tiles" % [a, b, link.centre])
	if guard != null and guard.cell != link.centre:
		errors.append("the crossing %s-%s: guard %d stands at %s, not on the centre %s"
				% [a, b, guard.id, guard.cell, link.centre])
	return errors


## Every walkable tile of a territory is connected to its node inside the territory.
static func _split_errors(map: AdventureMapDef, rules: AdventureRules, owner: PackedByteArray) -> PackedStringArray:
	var seeds := PackedInt32Array()
	for i in map.territories.size():
		var node := map.node_of(i)
		seeds.append(map.index(rules.object_def(node.def_id).entrance_cell(node.anchor)))
	var reached := TerritoryFlood.run(map.size, owner, seeds)
	var errors := PackedStringArray()
	var reported: Dictionary[int, bool] = {}
	for i in owner.size():
		if owner[i] == AdventureMapDef.NO_TERRITORY or reached[i] == 1 or reported.has(owner[i]):
			continue
		reported[owner[i]] = true
		errors.append("territory %s is split: %s can't reach its node"
				% [_letter(owner[i]), Vector2i(i % map.size.x, i / map.size.x)])
	return errors


## Every territory can be reached from the first one.
static func _reach_errors(map: AdventureMapDef, contacts: Dictionary[Vector2i, Vector2i]) -> PackedStringArray:
	var reached: Dictionary[int, bool] = {0: true}
	var grew := true
	while grew:
		grew = false
		for pair in contacts:
			if reached.has(pair.x) != reached.has(pair.y):
				reached[pair.x] = true
				reached[pair.y] = true
				grew = true
	var errors := PackedStringArray()
	for i in map.territories.size():
		if not reached.has(i):
			errors.append("territory %s can't be reached from territory %s" % [_letter(i), _letter(0)])
	return errors


static func _letter(territory: int) -> String:
	return AdventureMapAscii.territory_name(territory)
