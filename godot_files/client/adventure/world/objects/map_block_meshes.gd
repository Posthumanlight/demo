class_name MapBlockMeshes
extends RefCounted
## The blocks that stand in for models on the adventure map (docs/strategic design/world-map-view.md §1). A block has the
## real size of the thing: `boxes` is what the mesh, the height rule and tapping all go by. Everything here is measured
## from the footprint's top left corner on the ground.

## Walls are this much darker than the keep they stand around.
const WALL_SHADE := 0.28
## The colours are made for unlit tokens; in the sun they would be too bright.
const IN_THE_SUN := Color(0.7, 0.7, 0.7)


## One box, or low walls and the keep in their middle. What lies flat is as high as a mark on the ground.
static func boxes(style: MapMarkerStyle, footprint: Vector2i) -> Array[AABB]:
	if style.flat:
		return [_box(footprint, style.fill, GroundMark.LIFT)]
	if style.core >= 1.0:
		return [_box(footprint, style.fill, style.height)]
	return [_box(footprint, style.fill, style.base_height), _box(footprint, style.core, style.height)]


## Buildings are boxes. Things on a single tile have the shape of their token.
static func block(style: MapMarkerStyle, footprint: Vector2i) -> Mesh:
	var shape := style.shape if footprint == Vector2i.ONE else MapMarkerStyle.Shape.SQUARE
	var parts := boxes(style, footprint)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in parts.size():
		var is_wall := i < parts.size() - 1
		var prism := MapTokenMeshes.prism(shape, parts[i].size, style.color.darkened(WALL_SHADE) if is_wall else style.color)
		var middle := parts[i].get_center()
		tool.append_from(prism, 0, Transform3D(Basis(), Vector3(middle.x, 0.0, middle.z)))
	var material := StandardMaterial3D.new()
	material.albedo_color = IN_THE_SUN
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	tool.set_material(material)
	return tool.commit()


## Lays a letter or icon made for a 1 tile wide token on the highest part.
static func top_transform(style: MapMarkerStyle, footprint: Vector2i) -> Transform3D:
	var highest: AABB = boxes(style, footprint)[-1]
	var width := minf(highest.size.x, highest.size.z)
	var middle := highest.get_center()
	return Transform3D(Basis.from_scale(Vector3(width, 1.0, width)),
			Vector3(middle.x, highest.end.y + MapTokenMeshes.LIFT, middle.z))


static func _box(footprint: Vector2i, share: float, height: float) -> AABB:
	var room := Vector2(footprint) * BoardCoords.CELL_SIZE
	var size := room * share
	var corner := (room - size) * 0.5
	return AABB(Vector3(corner.x, 0.0, corner.y), Vector3(size.x, height, size.y))
