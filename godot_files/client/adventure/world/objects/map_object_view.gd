class_name MapObjectView
extends Node3D
## Everything that stands on the adventure map, at its real size (docs/strategic design/world-map-view.md §1): objects,
## guards, and a stand-in hero where each player starts. A kind without a model is a block with a letter: two draw calls
## for all of its kind.

## Key -> the tiles each one of its kind stands on.
var _places: Dictionary[StringName, Array] = {}
var _tops: Dictionary[StringName, Mesh] = {}


func build(map: AdventureMapDef, rules: AdventureRules, theme: MapMarkerTheme) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_tops.clear()
	_places = footprints(map, rules)
	for key in _places:
		var style := theme.style_for(key)
		if style.model != null:
			_show_models(key, style)
		else:
			_show_blocks(key, style)


## What stands on a map: key (an object's id, or the theme's GUARD and HERO) -> the tiles each one covers (Array[Rect2i]).
static func footprints(map: AdventureMapDef, rules: AdventureRules) -> Dictionary[StringName, Array]:
	var out: Dictionary[StringName, Array] = {}
	for item in map.objects:
		out.get_or_add(item.def_id, []).append(Rect2i(item.anchor, rules.object_def(item.def_id).size))
	for guard in map.guards:
		out.get_or_add(MapMarkerTheme.GUARD, []).append(Rect2i(guard.cell, Vector2i.ONE))
	for cell in WorldMeasurer.start_cells(map, rules):
		out.get_or_add(MapMarkerTheme.HERO, []).append(Rect2i(cell, Vector2i.ONE))
	return out


## How many of one kind there are.
func count(key: StringName) -> int:
	return _places[key].size() if _places.has(key) else 0


## Where one of a kind stands: its footprint's top left corner on the ground.
func transform_of(key: StringName, index: int) -> Transform3D:
	return Transform3D(Basis(), BoardCoords.cell_corner(_places[key][index].position))


## The mesh that carries the letter or icon of one kind; null for a kind with models.
func top_mesh(key: StringName) -> Mesh:
	return _tops.get(key)


func _show_blocks(key: StringName, style: MapMarkerStyle) -> void:
	var size: Vector2i = _places[key][0].size
	var blocks: Array[Transform3D] = []
	var letters: Array[Transform3D] = []
	var on_top := MapBlockMeshes.top_transform(style, size)
	for i in count(key):
		blocks.append(transform_of(key, i))
		letters.append(transform_of(key, i) * on_top)
	_tops[key] = MapTokenMeshes.top(style)
	add_child(MapTokenMeshes.layer("Blocks_%s" % key, MapBlockMeshes.block(style, size), blocks, true))
	add_child(MapTokenMeshes.layer("Letters_%s" % key, _tops[key], letters, false))


func _show_models(key: StringName, style: MapMarkerStyle) -> void:
	for i in count(key):
		var model: Node3D = style.model.instantiate()
		var middle := Vector2(_places[key][i].size) * 0.5 * BoardCoords.CELL_SIZE
		model.scale = Vector3.ONE * ModelFigure.fit_scale(ModelFigure.measure_body(model).size.y, style.height)
		model.position = transform_of(key, i).origin + Vector3(middle.x, 0.0, middle.y)
		add_child(model, true)
