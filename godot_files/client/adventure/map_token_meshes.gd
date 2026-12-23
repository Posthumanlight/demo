class_name MapTokenMeshes
extends RefCounted
## Builds the tokens of the strategic view from their MapMarkerStyle: a flat prism, and a letter or an icon to lie on top
## of it. Both are made for a token 1 tile wide; scale them with the instance's transform. The parts also make up the
## blocks of the 3D look (MapBlockMeshes).

const HEIGHT := 0.25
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


## Two nodes that draw a token of this style at every place: (x, y) = its middle in tiles, z = its width in tiles.
static func tokens(key: StringName, style: MapMarkerStyle, places: PackedVector3Array) -> Array[MultiMeshInstance3D]:
	var shapes: Array[Transform3D] = []
	var tops: Array[Transform3D] = []
	for place in places:
		shapes.append(_token_transform(place, 0.0))
		tops.append(_token_transform(place, HEIGHT + LIFT))
	var token := prism(style.shape, Vector3(1.0, HEIGHT, 1.0), style.color)
	return [layer("Shapes_%s" % key, token, shapes, false), layer("Tops_%s" % key, top(style), tops, false)]


## Where a token's mesh goes; `lift` is its height above the ground.
static func _token_transform(place: Vector3, lift: float) -> Transform3D:
	var width := place.z * BoardCoords.CELL_SIZE
	return Transform3D(Basis.from_scale(Vector3(width, 1.0, width)),
			Vector3(place.x * BoardCoords.CELL_SIZE, lift, place.y * BoardCoords.CELL_SIZE))


## A prism of this size standing on the ground around the origin, in one colour (also in its vertices, for meshes made of
## several).
static func prism(kind: MapMarkerStyle.Shape, size: Vector3, color: Color) -> Mesh:
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = SEGMENTS[kind]
	cylinder.rings = 1
	cylinder.height = 1.0
	# A square's corners are farther out than its sides.
	cylinder.top_radius = 0.5 * sqrt(2.0) if kind == MapMarkerStyle.Shape.SQUARE else 0.5
	cylinder.bottom_radius = cylinder.top_radius
	# The engine's prism is centred on its origin and has a corner in front; a square shows a side.
	var turn := Basis(Vector3.UP, PI / 4.0) if kind == MapMarkerStyle.Shape.SQUARE else Basis()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	var arrays := cylinder.get_mesh_arrays()
	var colors := PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(color)
	arrays[Mesh.ARRAY_COLOR] = colors
	return _placed(arrays, Transform3D(Basis.from_scale(size) * turn, Vector3(0.0, size.y * 0.5, 0.0)), material)


## The letter or icon, lying flat and readable from the south.
static func top(style: MapMarkerStyle) -> Mesh:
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
	text.curve_step = 4.0  # corners nobody sees at this size, for a third of the triangles
	material.albedo_color = Color.BLACK if style.color.get_luminance() > 0.4 else Color.WHITE
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _placed(text.get_mesh_arrays(), Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO), material)


## One node that draws a mesh at every place.
static func layer(layer_name: String, mesh: Mesh, places: Array[Transform3D], shadow: bool) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = places.size()
	for i in places.size():
		multimesh.set_instance_transform(i, places[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = layer_name
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


static func _placed(arrays: Array, move: Transform3D, material: Material) -> Mesh:
	arrays[Mesh.ARRAY_VERTEX] = move * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var turn := move.basis.inverse().transposed()  # keeps them upright on stretched meshes
	for i in normals.size():
		normals[i] = (turn * normals[i]).normalized()
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh
