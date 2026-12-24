class_name AdventureMapIndex
extends RefCounted
## Fast answers about an adventure map that never change during a match: what a step costs, what is visited where, who
## guards which tile. Built once per match and shared by every copy of its state. What is taken or beaten is the state's
## business.

var map: AdventureMapDef
var rules: AdventureRules
## Cost factor per tile (AdventureTravel.enter_costs).
var costs := PackedInt32Array()

var _objects: Dictionary[int, AdventureObject] = {}
var _guards: Dictionary[int, AdventureGuard] = {}
## Visit tile -> object ids.
var _visits: Dictionary[Vector2i, PackedInt32Array] = {}
## Tile -> ids of the guards on it and around it.
var _zones: Dictionary[Vector2i, PackedInt32Array] = {}


## Expects a map that passes AdventureMapValidator.
static func of(p_map: AdventureMapDef, p_rules: AdventureRules) -> AdventureMapIndex:
	var index := new()
	index.map = p_map
	index.rules = p_rules
	index.costs = AdventureTravel.enter_costs(p_map, p_rules)
	for item in p_map.objects:
		index._objects[item.id] = item
		_note(index._visits, p_rules.object_def(item.def_id).entrance_cell(item.anchor), item.id)
	for guard in p_map.guards:
		index._guards[guard.id] = guard
		for cell in AdventureTravel.guard_zone(guard):
			_note(index._zones, cell, guard.id)
	return index


## What a hero pays for one step; TileSearch.BLOCKED if the tile can't be entered.
func step_cost(from: Vector2i, to: Vector2i) -> int:
	return GridMath.step_base_cost(to - from) * costs[map.index(to)] if map.in_bounds(to) else TileSearch.BLOCKED


## Lookups give null when there is nothing.
func object(id: int) -> AdventureObject:
	return _objects.get(id)


func object_def(id: int) -> MapObjectDef:
	return rules.object_def(object(id).def_id)


func guard(id: int) -> AdventureGuard:
	return _guards.get(id)


## Ids of the objects visited on this tile, sorted.
func visited_at(cell: Vector2i) -> PackedInt32Array:
	return _visits.get(cell, PackedInt32Array())


## Ids of the guards on this tile or next to it, sorted.
func guards_near(cell: Vector2i) -> PackedInt32Array:
	return _zones.get(cell, PackedInt32Array())


static func _note(into: Dictionary[Vector2i, PackedInt32Array], cell: Vector2i, id: int) -> void:
	var ids: PackedInt32Array = into.get(cell, PackedInt32Array())
	ids.append(id)
	ids.sort()
	into[cell] = ids
