class_name GuardsView
extends Node3D
## The neutral guards of a map up close (docs/strategic design/world-map-view.md §1): each is its army's leading unit, standing
## still in a ring of the guards' colour. From farther away MapObjectView's flat icons lie there instead. There can be a dozen in
## view, so they are cheaper than heroes: no animation, no shadow, coarser meshes, and all rings in one draw call.

## Units larger than one tile are shrunk to this width, in tiles: a guard has one tile, and its neighbours are in use.
const MAX_WIDTH := 1.4
## How soon a mesh may get coarser with distance; 1 = as soon as nobody can see it.
const LOD_BIAS := 0.25

var _map: AdventureMapDef
var _rules: AdventureRules
var _visuals: UnitVisualCatalog
var _color := Color.WHITE
var _figures: Dictionary[int, UnitFigure] = {}
var _rings: MultiMeshInstance3D


## For a new map; nobody stands there yet. `color`: of the rings; no player may have it, for a guard can be the same unit as a
## hero.
func setup(map: AdventureMapDef, rules: AdventureRules, visuals: UnitVisualCatalog, color: Color) -> void:
	NodeChildren.clear(self)
	_figures.clear()
	_rings = null
	_map = map
	_rules = rules
	_visuals = visuals
	_color = color


## Exactly these guards stand there. Those that stood there already are kept as they are.
func show_guards(ids: PackedInt32Array) -> void:
	for id: int in _figures.keys():
		if not ids.has(id):
			_figures[id].queue_free()
			remove_child(_figures[id])
			_figures.erase(id)
	for id in ids:
		if not _figures.has(id):
			_add(_map.guard(id))
	_draw_rings()


## Null if it doesn't stand there.
func figure(id: int) -> UnitFigure:
	return _figures.get(id)


## Everybody who stands there.
func ids() -> PackedInt32Array:
	return PackedInt32Array(_figures.keys())


func _add(guard: AdventureGuard) -> void:
	var leader := _rules.unit(GuardArmies.of(_map, _rules, guard)[0].unit_id)
	var shown := FigureFactory.figure(_visuals.visual_for(leader.definition), 1, _color)
	shown.name = "Guard_%d" % guard.id
	shown.position = BoardCoords.cell_center(guard.cell)
	shown.scale = Vector3.ONE * minf(1.0, MAX_WIDTH / leader.size)
	for part: GeometryInstance3D in shown.find_children("*", "GeometryInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.lod_bias = LOD_BIAS
	add_child(shown)
	shown.freeze()
	_figures[guard.id] = shown


func _draw_rings() -> void:
	if _rings != null:
		_rings.queue_free()
		remove_child(_rings)
	var places: Array[Transform3D] = []
	for id in _figures:
		places.append(GroundMark.place(_figures[id].position))
	_rings = MapTokenMeshes.layer("Rings", UnitView.ring_mesh(1, _color, GroundMark.OUTLINE), places, false)
	add_child(_rings)
