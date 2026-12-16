class_name HighlightView
extends Node3D
## Translucent cell overlays drawn just above the ground, one named layer each.
## Callers only say which cells belong to a layer; colours and stacking live here.

const LAYER_REACH := &"reach"
const LAYER_PASS_ONLY := &"pass_only"
const LAYER_ZOC := &"zoc"
const LAYER_PATH := &"path"
const LAYER_ATTACK_TARGET := &"attack_target"
const LAYER_TARGET := &"target"
const LAYER_SELECTION := &"selection"
const LAYER_ACTIVE := &"active"
const LAYER_ABILITY_AREA := &"ability_area"
const LAYER_DEPLOY := &"deploy"

## Layer -> [colour, height above ground]. Later entries draw on top.
const LAYERS := {
	LAYER_DEPLOY: [Color(0.2, 0.85, 0.9, 0.3), 0.006],
	LAYER_ACTIVE: [Color(1.0, 0.85, 0.2, 0.55), 0.008],
	LAYER_REACH: [Color(0.3, 0.9, 0.4, 0.35), 0.01],
	LAYER_PASS_ONLY: [Color(0.95, 0.85, 0.3, 0.3), 0.012],
	LAYER_ZOC: [Color(0.95, 0.2, 0.2, 0.35), 0.014],
	LAYER_PATH: [Color(1.0, 1.0, 1.0, 0.45), 0.016],
	LAYER_ATTACK_TARGET: [Color(1.0, 0.4, 0.1, 0.6), 0.017],
	LAYER_TARGET: [Color(1.0, 1.0, 1.0, 0.8), 0.018],
	LAYER_ABILITY_AREA: [Color(0.75, 0.35, 1.0, 0.55), 0.019],
	LAYER_SELECTION: [Color(0.3, 0.6, 1.0, 0.6), 0.02],
}

var _layers: Dictionary[StringName, MultiMeshInstance3D] = {}


func _ready() -> void:
	for layer: StringName in LAYERS:
		_layers[layer] = _make_layer(layer, LAYERS[layer][0])


func show_cells(layer: StringName, cells: Array[Vector2i]) -> void:
	var multimesh := _layers[layer].multimesh
	multimesh.instance_count = cells.size()
	var lift := Vector3(0.0, LAYERS[layer][1], 0.0)
	for i in cells.size():
		multimesh.set_instance_transform(i, Transform3D(Basis(), BoardCoords.cell_center(cells[i]) + lift))


func clear(layer: StringName) -> void:
	_layers[layer].multimesh.instance_count = 0


func clear_all() -> void:
	for layer in _layers:
		clear(layer)


func _make_layer(layer: StringName, color: Color) -> MultiMeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * BoardCoords.CELL_SIZE * 0.92
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = material
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	var instance := MultiMeshInstance3D.new()
	instance.name = "Layer_%s" % layer
	instance.multimesh = multimesh
	add_child(instance)
	return instance
