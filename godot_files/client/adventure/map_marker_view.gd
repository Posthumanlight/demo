class_name MapMarkerView
extends Node3D
## Tokens on the adventure-map preview, one per object and guard. Every kind of token is two draw calls (MapTokenMeshes),
## so even the largest map stays below 40.

## Token width in shares of the footprint.
const WIDTH := 0.94

## Marker key -> its tokens: middle (x, y) and width (z), in tiles.
var _places: Dictionary[StringName, PackedVector3Array] = {}
var _tops: Dictionary[StringName, MultiMeshInstance3D] = {}


func build(map: AdventureMapDef, rules: AdventureRules, theme: MapMarkerTheme) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_places.clear()
	_tops.clear()
	for item in map.objects:
		_add(item.def_id, Rect2(item.anchor, rules.object_def(item.def_id).size))
	for guard in map.guards:
		_add(MapMarkerTheme.GUARD, Rect2(guard.cell, Vector2.ONE))
	for key in _places:
		var made := MapTokenMeshes.tokens(key, theme.style_for(key), _places[key])
		for layer in made:
			add_child(layer)
		_tops[key] = made[1]


## Tokens of one kind.
func count(key: StringName) -> int:
	return _places[key].size() if _places.has(key) else 0


func position_of(key: StringName, index: int) -> Vector3:
	return MapTokenMeshes.transform(_places[key][index], 0.0).origin


## The mesh that carries the letter or icon of one kind.
func top_mesh(key: StringName) -> Mesh:
	return _tops[key].multimesh.mesh


func _add(key: StringName, area: Rect2) -> void:
	var middle := area.get_center()
	var places: PackedVector3Array = _places.get(key, PackedVector3Array())
	places.append(Vector3(middle.x, middle.y, (area.size.x + area.size.y) * 0.5 * WIDTH))
	_places[key] = places
