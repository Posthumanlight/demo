class_name UnitView
extends Node3D
## One unit on the board: its figure, a base ring in the side colour (sized to the footprint) and the
## name/count label. The view stands at ground level on its footprint centre; only the figure turns.

const RING_INNER := 0.38
const RING_OUTER := 0.46
const RING_LIFT := 0.02
const LABEL_GAP := 0.35

var _figure: UnitFigure
var _ring: MeshInstance3D
var _label: Label3D


static func create(figure: UnitFigure, size: int, side_color: Color) -> UnitView:
	var view := new()
	view._figure = figure
	view.add_child(figure)
	view._ring = _make_ring(size, side_color)
	view.add_child(view._ring)
	view._label = _make_label()
	view._label.position = Vector3(0.0, figure.top_height() + LABEL_GAP, 0.0)
	view.add_child(view._label)
	return view


func figure() -> UnitFigure:
	return _figure


func set_label(text: String) -> void:
	_label.text = text


func label_text() -> String:
	return _label.text


func label_height() -> float:
	return _label.position.y


func ring_color() -> Color:
	return (_ring.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color


## Turns the figure (yaw only) toward `point`, given in this view's parent space. No-op on its own spot.
func face(point: Vector3) -> void:
	var direction := point - position
	direction.y = 0.0
	if direction.length() < 0.001:
		return
	_figure.rotation.y = atan2(direction.x, direction.z)


static func _make_ring(size: int, color: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	ring.name = "BaseRing"
	var mesh := TorusMesh.new()
	mesh.inner_radius = size * BoardCoords.CELL_SIZE * RING_INNER
	mesh.outer_radius = size * BoardCoords.CELL_SIZE * RING_OUTER
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	mesh.material = material
	ring.mesh = mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # a flat marker, not an object
	ring.scale = Vector3(1.0, 0.15, 1.0)  # flatten the tube into a disc rim
	ring.position = Vector3(0.0, RING_LIFT, 0.0)
	return ring


static func _make_label() -> Label3D:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.006
	return label
