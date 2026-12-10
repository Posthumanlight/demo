class_name UnitsView
extends Node3D
## Placeholder unit visuals (coloured blocks + name labels) and movement animation.
## Driven only by sim state at build time and by events afterwards.
## Meshy .glb models will replace the blocks via a unit-id -> scene mapping.

const STEP_SECONDS := 0.12
const FLYING_LIFT := 0.6

var _nodes: Dictionary[int, Node3D] = {}
var _sizes: Dictionary[int, int] = {}
var _offsets: Dictionary[int, Vector3] = {}


func build(state: BattleState, palette: SidePalette) -> void:
	for child in get_children():
		child.queue_free()
	_nodes.clear()
	for unit in state.sorted_units():
		var node := _make_unit(unit, palette.color_for(unit.side))
		_nodes[unit.id] = node
		_sizes[unit.id] = unit.size()
		node.position = _position_for(unit.id, unit.anchor)
		add_child(node)


## Animates a UnitMovedEvent step by step. Await it: `await units_view.play_move(event)`.
func play_move(event: UnitMovedEvent) -> void:
	var node: Node3D = _nodes.get(event.unit_id)
	if node == null:
		return
	var tween := create_tween()
	var previous := event.from
	for anchor in event.path:
		var seconds := STEP_SECONDS * (1.4 if GridMath.is_diagonal(anchor - previous) else 1.0)
		tween.tween_property(node, "position", _position_for(event.unit_id, anchor), seconds)
		previous = anchor
	await tween.finished


func _position_for(unit_id: int, anchor: Vector2i) -> Vector3:
	return BoardCoords.footprint_center(anchor, _sizes[unit_id]) + _offsets[unit_id]


func _make_unit(unit: BattleUnit, color: Color) -> Node3D:
	var size := unit.size()
	var body_height := 0.45 + 0.25 * size
	var lift := FLYING_LIFT if unit.movement_mode() == UnitDef.MODE_FLYING else 0.0
	_offsets[unit.id] = Vector3(0.0, body_height * 0.5 + lift, 0.0)

	var root := Node3D.new()
	root.name = "Unit_%d" % unit.id
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	var width := size * BoardCoords.CELL_SIZE * 0.7
	mesh.size = Vector3(width, body_height, width)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	body.mesh = mesh
	root.add_child(body)

	var label := Label3D.new()
	label.text = "%s x%d\n#%d" % [unit.display_name(), unit.health.count, unit.id]
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.006
	label.position = Vector3(0.0, body_height * 0.5 + 0.35, 0.0)
	root.add_child(label)
	return root
