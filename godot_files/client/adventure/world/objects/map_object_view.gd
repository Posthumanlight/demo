class_name MapObjectView
extends Node3D
## Everything that stands on the adventure map, at its real size (docs/strategic design/world-map-view.md §1): objects,
## guards, and a stand-in hero where each player starts. A kind without a model is a block with a letter: two draw calls
## for all of its kind. Flat icons on the ground are one.

var _places: MapPlaces
var _theme: MapMarkerTheme
var _tops: Dictionary[StringName, Mesh] = {}
## Key -> the nodes that draw this kind (Array[Node]).
var _nodes: Dictionary[StringName, Array] = {}
## Kinds that somebody else draws now.
var _hidden: Dictionary[StringName, bool] = {}


## The list is kept, not copied: whoever changes it calls `update`.
func build(places: MapPlaces, theme: MapMarkerTheme) -> void:
	NodeChildren.clear(self)
	_nodes.clear()
	_tops.clear()
	_places = places
	_theme = theme
	for key in places.keys():
		update(key)


## Draws one kind anew, after some of it came or went.
func update(key: StringName) -> void:
	for node: Node in _nodes.get(key, []):
		remove_child(node)
		node.queue_free()
	_nodes[key] = []
	if count(key) == 0:
		return
	var style := _theme.style_for(key)
	if style.model != null:
		_show_models(key, style)
	elif style.flat:
		_show_icons(key, style)
	else:
		_show_blocks(key, style)


## Draws a kind or leaves it out; it stays that way whatever comes or goes.
func set_shown(key: StringName, on: bool) -> void:
	_hidden[key] = not on
	for node: Node3D in _nodes.get(key, []):
		node.visible = on


func is_shown(key: StringName) -> bool:
	return not _hidden.get(key, false)


## How many of one kind there are.
func count(key: StringName) -> int:
	return _places.areas(key).size() if _places != null else 0


## Where one of a kind stands: its footprint's top left corner on the ground.
func transform_of(key: StringName, index: int) -> Transform3D:
	return Transform3D(Basis(), BoardCoords.cell_corner(_places.areas(key)[index].position))


## The mesh that carries the letter or icon of one kind; null for a kind without blocks.
func top_mesh(key: StringName) -> Mesh:
	return _tops.get(key)


func _show_blocks(key: StringName, style: MapMarkerStyle) -> void:
	var size := _places.areas(key)[0].size
	var blocks: Array[Transform3D] = []
	var letters: Array[Transform3D] = []
	var on_top := MapBlockMeshes.top_transform(style, size)
	for i in count(key):
		blocks.append(transform_of(key, i))
		letters.append(transform_of(key, i) * on_top)
	_tops[key] = MapTokenMeshes.top(style)
	_add(key, MapTokenMeshes.layer("Blocks_%s" % key, MapBlockMeshes.block(style, size), blocks, true))
	_add(key, MapTokenMeshes.layer("Letters_%s" % key, _tops[key], letters, false))


func _show_icons(key: StringName, style: MapMarkerStyle) -> void:
	var places: Array[Transform3D] = []
	for area in _places.areas(key):
		places.append(GroundMark.place(BoardCoords.cell_center(area.position)))
	var radius := style.fill * 0.5 * BoardCoords.CELL_SIZE - GroundMark.OUTLINE
	_add(key, MapTokenMeshes.layer("Icons_%s" % key, GroundMark.disc(radius, style.color, GroundMark.OUTLINE, style.icon),
			places, false))


func _show_models(key: StringName, style: MapMarkerStyle) -> void:
	for area in _places.areas(key):
		var model: Node3D = style.model.instantiate()
		var middle := Vector2(area.size) * 0.5 * BoardCoords.CELL_SIZE
		model.scale = Vector3.ONE * ModelFigure.fit_scale(ModelFigure.measure_body(model).size.y, style.height)
		model.position = BoardCoords.cell_corner(area.position) + Vector3(middle.x, 0.0, middle.y)
		_add(key, model)


func _add(key: StringName, node: Node3D) -> void:
	node.visible = is_shown(key)
	add_child(node, true)
	_nodes[key].append(node)
