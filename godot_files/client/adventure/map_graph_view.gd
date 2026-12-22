class_name MapGraphView
extends Node3D
## The global view of an adventure map: tokens for cities and control nodes, lines for the links between them, the names
## of the regions and the strength of the guard in each crossing. Sizes follow the map, so the picture of a whole map
## looks the same for small and large ones.

## All sizes in shares of the map's longer side.
const CITY_WIDTH := 0.055
const NODE_WIDTH := 0.034
const OPEN_WIDTH := 0.0045
const CROSSING_WIDTH := 0.013
const STRENGTH_HEIGHT := 0.022
const OPEN_COLOR := Color(1.0, 1.0, 1.0)
const CROSSING_COLOR := Color(0.10, 0.10, 0.13)
const STRENGTH_COLOR := Color(1.0, 0.55, 0.45)
const LINE_LIFT := 0.03
const FONT_SIZE := 64

var _unit := 1.0


func build(model: MapGraphModel, theme: MapMarkerTheme) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_unit = maxi(model.size.x, model.size.y)
	_add_lines("OpenLinks", model, false, OPEN_WIDTH, OPEN_COLOR, LINE_LIFT)
	_add_lines("Crossings", model, true, CROSSING_WIDTH, CROSSING_COLOR, LINE_LIFT * 2.0)
	_add_tokens(MapObjectDef.Category.CITY, model, theme, CITY_WIDTH)
	_add_tokens(MapObjectDef.Category.CONTROL_NODE, model, theme, NODE_WIDTH)
	for label in model.region_labels:
		_add_label(label.text(), label.position, MapGraphModel.LABEL_HEIGHT, Color.WHITE)
	for edge in model.edges:
		if edge.guard_strength > 0:
			_add_label(str(edge.guard_strength), edge.via, STRENGTH_HEIGHT, STRENGTH_COLOR)


## Everything written on the map, in the order it was added.
func texts() -> Array:
	return get_children().filter(func(child: Node) -> bool: return child is Label3D) \
			.map(func(label: Label3D) -> String: return label.text)


func _add_tokens(category: MapObjectDef.Category, model: MapGraphModel, theme: MapMarkerTheme, width: float) -> void:
	var is_city := category == MapObjectDef.Category.CITY
	var places := PackedVector3Array()
	for node in model.nodes:
		if node.is_city == is_city:
			places.append(Vector3(node.position.x, node.position.y, width * _unit))
	if places.is_empty():
		return
	var key := &"city" if is_city else &"control_node"
	for layer in MapTokenMeshes.tokens(key, theme.style_for(key), places):
		add_child(layer)


## All lines of one kind as one flat mesh; a crossing's line runs through its corridor.
func _add_lines(line_name: String, model: MapGraphModel, crossings: bool, width: float, color: Color,
		lift: float) -> void:
	var corners := PackedVector3Array()
	for edge in model.edges:
		if edge.is_crossing != crossings:
			continue
		var from := model.nodes[edge.from].position
		var to := model.nodes[edge.to].position
		var points := PackedVector2Array([from, edge.via, to]) if crossings else PackedVector2Array([from, to])
		for i in points.size() - 1:
			corners.append_array(_strip(points[i], points[i + 1], width * _unit, lift))
	if corners.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	var instance := MeshInstance3D.new()
	instance.name = line_name
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


## Two triangles along a line, a little longer than it so that bends have no gaps.
static func _strip(from: Vector2, to: Vector2, width: float, lift: float) -> PackedVector3Array:
	var along := (to - from).normalized() * width * 0.5
	var side := along.orthogonal()
	var flat: Array[Vector2] = [from - along - side, to + along - side, to + along + side, from - along + side]
	var out := PackedVector3Array()
	for i: int in [0, 1, 2, 0, 2, 3]:
		out.append(Vector3(flat[i].x, 0.0, flat[i].y) * BoardCoords.CELL_SIZE + Vector3.UP * lift)
	return out


func _add_label(text: String, at: Vector2, height: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	RenderOrder.world_label(label)
	label.modulate = color
	label.font_size = FONT_SIZE
	label.outline_size = FONT_SIZE / 4
	label.pixel_size = height * _unit * BoardCoords.CELL_SIZE / FONT_SIZE
	label.position = Vector3(at.x, 0.0, at.y) * BoardCoords.CELL_SIZE + Vector3.UP * MapTokenMeshes.HEIGHT
	add_child(label)
