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
	var regions := _start_regions(map)
	var homes := start_cells(map, rules)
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


## Where each player starts, in the order of their slots: the visit tile of their first city, or of their first control
## node without one.
static func start_cells(map: AdventureMapDef, rules: AdventureRules) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for region in _start_regions(map):
		out.append(_home(map, rules, region))
	return out


## Region indices in the order of their player slots.
static func _start_regions(map: AdventureMapDef) -> PackedInt32Array:
	var by_slot: Dictionary[int, int] = {}
	for i in map.regions.size():
		if map.regions[i].start_slot > 0:
			by_slot[map.regions[i].start_slot] = i
	var slots := by_slot.keys()
	slots.sort()
	var out := PackedInt32Array()
	for slot: int in slots:
		out.append(by_slot[slot])
	return out


## Visit tile of the region's first city, or of its first control node if it has no city.
static func _home(map: AdventureMapDef, rules: AdventureRules, region: int) -> Vector2i:
	var first := Vector2i(-1, -1)
	for i in map.territories.size():
		if map.territories[i].region != region:
			continue
		var node := map.node_of(i)
		var def := rules.object_def(node.def_id)
		if def.category == MapObjectDef.Category.CITY:
			return def.entrance_cell(node.anchor)
		if first.x < 0:
			first = def.entrance_cell(node.anchor)
	return first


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
