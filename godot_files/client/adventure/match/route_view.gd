class_name RouteView
extends Node3D
## A hero's route on the map (docs/ui/match-screen.md §2): a mark per tile, in the colour of the day it is walked on, bigger
## ones where the hero is stopped and at the end. Every mark has a dark rim, so it can be seen on any ground. One draw call per
## kind, however long the way is.

enum Kind { TODAY, LATER, STOP, TARGET }

const COLORS: Dictionary[Kind, Color] = {
	Kind.TODAY: Color(0.1, 0.95, 0.15),
	Kind.LATER: Color(0.95, 0.95, 0.95),
	Kind.STOP: Color(1.0, 0.05, 0.02),
	Kind.TARGET: Color(1.0, 0.7, 0.0),
}
## In tiles.
const WIDTHS: Dictionary[Kind, float] = {Kind.TODAY: 0.3, Kind.LATER: 0.22, Kind.STOP: 0.6, Kind.TARGET: 0.55}
const SHAPES: Dictionary[Kind, MapMarkerStyle.Shape] = {
	Kind.TODAY: MapMarkerStyle.Shape.DISC,
	Kind.LATER: MapMarkerStyle.Shape.DISC,
	Kind.STOP: MapMarkerStyle.Shape.DIAMOND,
	Kind.TARGET: MapMarkerStyle.Shape.HEX,
}
const HEIGHT := 0.06
const RIM := 0.12
const RIM_COLOR := Color(0.04, 0.05, 0.04)
## From far away the marks are this much bigger.
const STRATEGIC_SCALE := 3.0

var _layers: Dictionary[Kind, MultiMeshInstance3D] = {}
var _route: HeroRoute
var _scale := 1.0


func _init() -> void:
	for kind: Kind in Kind.values():
		_layers[kind] = MapTokenMeshes.layer("Route%s" % String(Kind.keys()[kind]).capitalize(), _mark(kind), [], false)
		add_child(_layers[kind])


## Null shows none.
func show_route(route: HeroRoute) -> void:
	_route = route
	var places: Dictionary[Kind, Array] = {}
	for kind: Kind in Kind.values():
		places[kind] = []
	if route != null:
		for i in route.path.size():
			places[_kind_of(route, i)].append(BoardCoords.cell_center(route.path[i]))
	for kind: Kind in _layers:
		var multimesh := _layers[kind].multimesh
		multimesh.instance_count = places[kind].size()
		for i in places[kind].size():
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * _scale), places[kind][i]))


func set_strategic(on: bool) -> void:
	_scale = STRATEGIC_SCALE if on else 1.0
	show_route(_route)


func mark_scale() -> float:
	return _scale


func count(kind: Kind) -> int:
	return _layers[kind].multimesh.instance_count


## The coloured mark on a dark one that is a little wider.
static func _mark(kind: Kind) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := WIDTHS[kind] + RIM
	tool.append_from(MapTokenMeshes.prism(SHAPES[kind], Vector3(rim, HEIGHT * 0.5, rim), RIM_COLOR), 0, Transform3D())
	tool.append_from(MapTokenMeshes.prism(SHAPES[kind], Vector3(WIDTHS[kind], HEIGHT, WIDTHS[kind]), COLORS[kind]), 0,
			Transform3D())
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	tool.set_material(material)
	return tool.commit()


static func _kind_of(route: HeroRoute, step: int) -> Kind:
	if route.stops.has(step):
		return Kind.STOP
	if step == route.path.size() - 1:
		return Kind.TARGET
	return Kind.TODAY if route.day_of_step[step] == 0 else Kind.LATER
