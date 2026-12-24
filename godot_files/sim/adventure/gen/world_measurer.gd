class_name WorldMeasurer
extends RefCounted
## Measures a finished map (strategic-map-generation.md §6). Expects a map that passes AdventureMapValidator.

const NEAREST_NODES := 3


static func measure(map: AdventureMapDef, rules: AdventureRules) -> WorldMetrics:
	var out := WorldMetrics.new()
	out.territory_tiles.resize(map.territories.size())
	for owner in map.territory:
		if owner != AdventureMapDef.NO_TERRITORY:
			out.territory_tiles[owner] += 1
	var regions := StartPlaces.regions(map)
	var homes := StartPlaces.cells(map, rules)
	var costs := AdventureTravel.enter_costs(map, rules)
	for i in regions.size():
		var field := TileSearch.run(map.size, costs, PackedInt32Array([map.index(homes[i])]))
		out.starts.append({
			&"nodes": _nearest_nodes(map, rules, field, regions[i], homes[i]),
			&"crossing": _nearest_crossing(map, field, regions[i]),
			&"enemy": _nearest(field, homes.filter(func(home: Vector2i) -> bool: return home != homes[i]), 1),
			&"tiles": _tiles(map, out.territory_tiles, regions[i]),
			&"value": _value(map, rules, regions[i]),
		})
	out.compare(rules.tuning)
	return out


## Travel cost to the region's nearest control nodes, added up. Nodes of other regions lie behind a guard.
static func _nearest_nodes(map: AdventureMapDef, rules: AdventureRules, field: TileField, region: int,
		home: Vector2i) -> int:
	var cells: Array[Vector2i] = []
	for i in map.territories.size():
		if map.territories[i].region != region:
			continue
		var node := map.node_of(i)
		var def := rules.object_def(node.def_id)
		if def.category == MapObjectDef.Category.CONTROL_NODE and def.entrance_cell(node.anchor) != home:
			cells.append(def.entrance_cell(node.anchor))
	return _nearest(field, cells, NEAREST_NODES)


static func _nearest_crossing(map: AdventureMapDef, field: TileField, region: int) -> int:
	var cells: Array[Vector2i] = []
	for link in map.links:
		if link.is_crossing() and (map.territories[link.a].region == region or map.territories[link.b].region == region):
			cells.append(link.centre)
	return _nearest(field, cells, 1)


## The `count` smallest costs to any of `cells`, added up; 0 without cells.
static func _nearest(field: TileField, cells: Array[Vector2i], count: int) -> int:
	var costs := PackedInt32Array()
	for cell in cells:
		costs.append(field.cost_at(cell))
	costs.sort()
	var sum := 0
	for i in mini(count, costs.size()):
		sum += costs[i]
	return sum


static func _tiles(map: AdventureMapDef, territory_tiles: PackedInt32Array, region: int) -> int:
	var sum := 0
	for i in territory_tiles.size():
		if map.territories[i].region == region:
			sum += territory_tiles[i]
	return sum


static func _value(map: AdventureMapDef, rules: AdventureRules, region: int) -> int:
	var sum := 0
	for item in map.objects:
		if map.territories[item.territory].region == region:
			sum += rules.object_def(item.def_id).value
	return sum
