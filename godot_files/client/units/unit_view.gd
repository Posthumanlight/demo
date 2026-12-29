class_name UnitView
extends Node3D
## One unit on the board: its figure, a base ring in the side colour (sized to the footprint) and the
## name/count label. The view stands at ground level on its footprint centre; only the figure turns, lunges and is
## knocked back, so the ring and label always mark the unit's cell.

const RING_INNER := 0.38
const RING_OUTER := 0.46
const RING_LIFT := 0.02
## The tube is flattened into a disc's rim, so its own roundness is never seen (the engine's default is 4096 triangles a ring).
const RING_PLACE := Transform3D(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.15, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(0.0, RING_LIFT, 0.0))
const RING_SIDES := 48
const RING_TUBE_SIDES := 4
const LABEL_GAP := 0.35
const TURN_SECONDS := 0.12
## How far a hit pushes a 1x1 figure away, in board metres (bigger units less), and how fast it goes and returns.
const KNOCK := 0.1
const KNOCK_OUT_SECONDS := 0.05
const KNOCK_BACK_SECONDS := 0.2

var _figure: UnitFigure
var _ring: MeshInstance3D
var _label: Label3D
var _size := 1
var _lunge := Vector3.ZERO
var _lunge_run := 0
var _knock := Vector3.ZERO
var _knock_tween: Tween
var _turn_tween: Tween


static func create(figure: UnitFigure, size: int, side_color: Color) -> UnitView:
	var view := new()
	view._figure = figure
	view._size = size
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
	_stop(_turn_tween)
	var direction := _flat(point - position)
	if not direction.is_zero_approx():
		_figure.rotation.y = atan2(direction.x, direction.z)


## Like `face`, but turns there over TURN_SECONDS, the short way round.
func turn_to(point: Vector3) -> void:
	_stop(_turn_tween)
	var direction := _flat(point - position)
	if direction.is_zero_approx():
		return
	var from := _figure.rotation.y
	var to := atan2(direction.x, direction.z)
	_turn_tween = create_tween()
	_turn_tween.tween_method(func(share: float) -> void: _figure.rotation.y = lerp_angle(from, to, share),
		0.0, 1.0, TURN_SECONDS)


## Starts a lunge and returns its id for `set_lunge`. A lunge still running stops moving the figure.
func begin_lunge() -> int:
	_lunge_run += 1
	return _lunge_run


## Where lunge `run` has the figure, relative to the unit's cell.
func set_lunge(offset: Vector3, run: int) -> void:
	if run != _lunge_run:
		return
	_lunge = offset
	_place_figure()


## Pushes the figure along `direction` (its length doesn't matter) and lets it come back.
func knock(direction: Vector3) -> void:
	_stop(_knock_tween)
	var away := _flat(direction) * knock_distance(_size)
	_knock_tween = create_tween()
	_knock_tween.tween_method(_set_knock, _knock, away, KNOCK_OUT_SECONDS)
	_knock_tween.tween_method(_set_knock, away, Vector3.ZERO, KNOCK_BACK_SECONDS)


static func knock_distance(size: int) -> float:
	return KNOCK / size


func _set_knock(offset: Vector3) -> void:
	_knock = offset
	_place_figure()


func _place_figure() -> void:
	_figure.position = _lunge + _knock


static func _stop(tween: Tween) -> void:
	if tween != null:
		tween.kill()


## The direction on the ground (unit length), or zero.
static func _flat(direction: Vector3) -> Vector3:
	direction.y = 0.0
	return direction.normalized() if direction.length() > 0.001 else Vector3.ZERO


static func _make_ring(size: int, color: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	ring.name = "BaseRing"
	ring.mesh = ring_mesh(size, color)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # a flat marker, not an object
	ring.transform = RING_PLACE
	return ring


## The ring under a footprint of `size` tiles; RING_PLACE puts it on the ground. Fewer `sides` for whoever draws many at once.
static func ring_mesh(size: int, color: Color, sides := RING_SIDES) -> Mesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = size * BoardCoords.CELL_SIZE * RING_INNER
	mesh.outer_radius = size * BoardCoords.CELL_SIZE * RING_OUTER
	mesh.rings = sides
	mesh.ring_segments = RING_TUBE_SIDES
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	mesh.material = material
	return mesh


static func _make_label() -> Label3D:
	var label := Label3D.new()
	RenderOrder.world_label(label)
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.006
	return label
