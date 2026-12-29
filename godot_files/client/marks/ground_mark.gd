class_name GroundMark
extends RefCounted
## Round marks lying on the ground: the rings under units, heroes, guards and sites, a hero's selection disc, flat icons. A mark
## is a square of two triangles; ground_mark.gdshader draws the circle. For many of one kind give the mesh to a MultiMesh.

const SHADER := preload("res://client/marks/ground_mark.gdshader")
## Height of a mark above the ground, over the highlight overlay (OverlaySurface).
const LIFT := 0.02
## Outline of light marks that must be seen on every ground, snow included, in metres.
const OUTLINE := 0.035
## Free space around a mark, in metres, for soft edges and for lines the shader widens when they are far away.
const MARGIN := 0.08
## The picture's corners stay inside the disc.
const ICON_SHARE := 0.7


## Radii and the outline's width in metres.
static func ring(inner: float, outer: float, color: Color, outline := 0.0) -> Mesh:
	return _mark(inner, outer, color, outline)


## A filled circle, with a picture lying on it that is read from the south.
static func disc(radius: float, color: Color, outline := 0.0, icon: Texture2D = null) -> Mesh:
	var mesh := _mark(0.0, radius, color, outline)
	if icon != null:
		var material := _material(mesh)
		material.set_shader_parameter(&"icon", icon)
		material.set_shader_parameter(&"icon_size", radius * 2.0 * ICON_SHARE)
	return mesh


## One mark around its parent's origin. `priority`: its place in RenderOrder.
static func node(mesh: Mesh, priority := RenderOrder.MARK) -> MeshInstance3D:
	_material(mesh).render_priority = priority
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.transform = place(Vector3.ZERO)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


## Where a mark around this point of the ground goes.
static func place(at: Vector3) -> Transform3D:
	return Transform3D(Basis(), at + Vector3.UP * LIFT)


static func color_of(mesh: Mesh) -> Color:
	return _material(mesh).get_shader_parameter(&"color")


static func set_color(mesh: Mesh, color: Color) -> void:
	_material(mesh).set_shader_parameter(&"color", color)


static func _mark(inner: float, outer: float, color: Color, outline: float) -> Mesh:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.render_priority = RenderOrder.MARK
	for parameter: Array in [[&"inner", inner], [&"outer", outer], [&"color", color], [&"outline", outline], [&"icon_size", 0.0]]:
		material.set_shader_parameter(parameter[0], parameter[1])
	var square := PlaneMesh.new()
	square.size = Vector2.ONE * 2.0 * (outer + outline + MARGIN)
	square.material = material
	return square


static func _material(mesh: Mesh) -> ShaderMaterial:
	return mesh.surface_get_material(0) as ShaderMaterial
