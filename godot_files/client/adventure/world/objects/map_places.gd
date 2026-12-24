class_name MapPlaces
extends RefCounted
## Which things stand on the adventure map and which tiles they cover: the one list that drawing (MapObjectView) and tapping
## (WorldPicker) go by. Made from a map, or from the state of a match, and then kept up to date with `remove`. No Nodes.


## One thing.
class Place:
	extends RefCounted
	## Object or guard id; 0 for a stand-in hero.
	var id := 0
	var area := Rect2i()


## An object's def id, or MapMarkerTheme.GUARD / HERO -> Array of Place.
var _places: Dictionary[StringName, Array] = {}


## A map before a match: everything on it, and a stand-in hero where each player starts.
static func of_map(map: AdventureMapDef, rules: AdventureRules) -> MapPlaces:
	var out := new()
	for item in map.objects:
		out._add(item.def_id, item.id, Rect2i(item.anchor, rules.object_def(item.def_id).size))
	for guard in map.guards:
		out._add(MapMarkerTheme.GUARD, guard.id, Rect2i(guard.cell, Vector2i.ONE))
	for cell in StartPlaces.cells(map, rules):
		out._add(MapMarkerTheme.HERO, 0, Rect2i(cell, Vector2i.ONE))
	return out


## What is left of it during a match, without the heroes: they walk about and are drawn by themselves.
static func of_state(state: AdventureState) -> MapPlaces:
	var out := of_map(state.map, state.rules)
	out._places.erase(MapMarkerTheme.HERO)
	for key in out.keys():
		for id in out.ids(key):
			if state.is_taken(id) or state.is_beaten(id):
				out.remove(id)
	return out


func keys() -> Array[StringName]:
	return _places.keys()


## The tiles each one of a kind covers.
func areas(key: StringName) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for place: Place in _places.get(key, []):
		out.append(place.area)
	return out


func ids(key: StringName) -> PackedInt32Array:
	var out := PackedInt32Array()
	for place: Place in _places.get(key, []):
		out.append(place.id)
	return out


## Takes an object or guard away and gives its key; empty if it isn't there.
func remove(id: int) -> StringName:
	for key in _places:
		var left := _places[key].filter(func(place: Place) -> bool: return place.id != id)
		if left.size() == _places[key].size():
			continue
		if left.is_empty():
			_places.erase(key)
		else:
			_places[key] = left
		return key
	return &""


func _add(key: StringName, id: int, area: Rect2i) -> void:
	var place := Place.new()
	place.id = id
	place.area = area
	_places.get_or_add(key, []).append(place)
