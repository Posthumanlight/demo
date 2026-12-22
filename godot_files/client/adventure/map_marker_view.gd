class_name MapMarkerView
extends Node3D
## Tokens on the adventure-map preview, one per object and guard. Every kind of token is two MultiMeshes (the shape, and
## its letter or icon on top), so even the largest map stays below 40 draw calls.

const HEIGHT := 0.25
## Token width in shares of the footprint.
const WIDTH := 0.94
## Letter height and icon size in shares of the token's width.
const LETTER := 0.62
const ICON := 0.72
const FONT_SIZE := 48
const LIFT := 0.01
const SEGMENTS: Dictionary[MapMarkerStyle.Shape, int] = {
	MapMarkerStyle.Shape.DISC: 24,
	MapMarkerStyle.Shape.SQUARE: 4,
	MapMarkerStyle.Shape.DIAMOND: 4,
	MapMarkerStyle.Shape.HEX: 6,
}

## Marker key -> the footprints (Rect2, in tiles) its tokens stand on.
var _areas: Dictionary[StringName, Array] = {}
var _tops: Dictionary[StringName, MultiMeshInstance3D] = {}


func build(map: AdventureMapDef, rules: AdventureRules, theme: MapMarkerTheme) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_areas.clear()
	_tops.clear()
	for item in map.objects:
		var def := rules.object_def(item.def_id)
		_add(item.def_id, Rect2(item.anchor, def.size))
	for guard in map.guards:
		_add(MapMarkerTheme.GUARD, Rect2(guard.cell, Vector2.ONE))
	for key in _areas:
		var style := theme.style_for(key)
		_layer("Shapes_%s" % key, _shape_mesh(style), _areas[key], 0.0)
		_tops[key] = _layer("Tops_%s" % key, _top_mesh(style), _areas[key], HEIGHT + LIFT)
		_tops[key].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Tokens of one kind.
func count(key: StringName) -> int:
	return _areas[key].size() if _areas.has(key) else 0


func position_of(key: StringName, index: int) -> Vector3:
	return _token_transform(_areas[key][index], 0.0).origin


## The mesh that carries the letter or icon of one kind.
func top_mesh(key: StringName) -> Mesh:
	return _tops[key].multimesh.mesh


func _add(key: StringName, area: Rect2) -> void:
	if not _areas.has(key):
		_areas[key] = []
	_areas[key].append(area)


## One instance of the mesh on each area.
func _layer(layer_name: String, mesh: Mesh, areas: Array, lift: float) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = areas.size()
	for i in areas.size():
		multimesh.set_instance_transform(i, _token_transform(areas[i], lift))
	var instance := MultiMeshInstance3D.new()
	instance.name = layer_name
	instance.multimesh = multimesh
	add_child(instance)
	return instance


## Scales a mesh made for a token 1 tile wide to its footprint, on the middle of it.
static func _token_transform(area: Rect2, lift: float) -> Transform3D:
	var width := (area.size.x + area.size.y) * 0.5 * WIDTH * BoardCoords.CELL_SIZE
	var middle := area.get_center() * BoardCoords.CELL_SIZE
	return Transform3D(Basis.from_scale(Vector3(width, 1.0, width)), Vector3(middle.x, lift, middle.y))


## A prism standing on the ground, 1 wide.
static func _shape_mesh(style: MapMarkerStyle) -> Mesh:
	var prism := CylinderMesh.new()
	prism.radial_segments = SEGMENTS[style.shape]
	prism.rings = 1
	prism.height = HEIGHT
	# A square's corners are farther out than its sides.
	prism.top_radius = 0.5 * sqrt(2.0) if style.shape == MapMarkerStyle.Shape.SQUARE else 0.5
	prism.bottom_radius = prism.top_radius
	# The engine's prism is centred on its origin and has a corner in front; a square shows a side.
	var turn := Basis(Vector3.UP, PI / 4.0) if style.shape == MapMarkerStyle.Shape.SQUARE else Basis()
	var arrays := prism.get_mesh_arrays()
	var moved := Transform3D(turn, Vector3(0.0, HEIGHT * 0.5, 0.0))
	arrays[Mesh.ARRAY_VERTEX] = moved * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	arrays[Mesh.ARRAY_NORMAL] = Transform3D(turn, Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	arrays[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.albedo_color = style.color
	material.roughness = 1.0
	mesh.surface_set_material(0, material)
	return mesh


## The letter or icon, lying flat and readable from the south.
static func _top_mesh(style: MapMarkerStyle) -> Mesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if style.icon != null:
		var plane := PlaneMesh.new()
		plane.size = Vector2(ICON, ICON)
		material.albedo_texture = style.icon
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		plane.material = material
		return plane
	var text := TextMesh.new()
	text.text = style.letter
	text.font_size = FONT_SIZE
	text.pixel_size = LETTER / FONT_SIZE
	text.depth = 0.0
	material.albedo_color = Color.BLACK if style.color.get_luminance() > 0.4 else Color.WHITE
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var flat := ArrayMesh.new()
	var arrays := text.get_mesh_arrays()
	arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO) \
			* (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	arrays[Mesh.ARRAY_NORMAL] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	flat.surface_set_material(0, material)
	return flat
