class_name TerrainView
extends Node3D
## The land of the adventure map (world-map-view.md §4): one material over chunks of tiles, so that only what is near is
## drawn. The strategic look replaces the chunks by one flat plane.

const SHADER := preload("res://client/adventure/world/terrain/world_ground.gdshader")
const LAYERS := preload("res://assets/world/ground/ground_layers.png")
const NOISE := preload("res://assets/world/ground/noise.png")
## Tiles a side of a chunk.
const CHUNK := 32

var _material := ShaderMaterial.new()
var _strategic := false
var _chunks: Node3D
var _plane: MeshInstance3D


func _init() -> void:
	_material.shader = SHADER
	_material.set_shader_parameter(&"layers", LAYERS)
	_material.set_shader_parameter(&"noise", NOISE)


func build(map: AdventureMapDef, rules: AdventureRules, style: WorldStyle, relief: TerrainRelief) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var tiles := ImageTexture.create_from_image(TerrainTiles.image(map, rules, style))
	_material.set_shader_parameter(&"tiles", tiles)
	_material.set_shader_parameter(&"tiles_smooth", tiles)
	_material.set_shader_parameter(&"depth_steps", TerrainTiles.DEPTH_STEPS)
	_material.set_shader_parameter(&"map_size", map.size)
	_material.set_shader_parameter(&"margin", TerrainRelief.MARGIN)
	_material.set_shader_parameter(&"road_layer", style.layer_index(style.look_for(AdventureRules.ROAD).ground))
	var area := Rect2i(Vector2i.ZERO, map.size).grow(TerrainRelief.MARGIN)
	_chunks = Node3D.new()
	_chunks.name = "Chunks"
	add_child(_chunks)
	for y in range(area.position.y, area.end.y, CHUNK):
		for x in range(area.position.x, area.end.x, CHUNK):
			var chunk := Rect2i(x, y, CHUNK, CHUNK).intersection(area)
			# The flat land casts no shadow: nobody would see it, and it costs as much as drawing the land again.
			_add_mesh(TerrainMesher.land(relief, chunk), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			_add_mesh(TerrainMesher.mountain_shadow(relief, chunk),
					GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	_add_plane(Rect2(area))
	set_strategic(_strategic)


func set_strategic(on: bool) -> void:
	_strategic = on
	if _chunks != null:
		_chunks.visible = not on
		_plane.visible = on


func _add_mesh(arrays: Array, shadow: GeometryInstance3D.ShadowCastingSetting) -> void:
	if arrays.is_empty():
		return
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _material
	part.cast_shadow = shadow
	_chunks.add_child(part)


func _add_plane(area: Rect2) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = area.size
	mesh.center_offset = Vector3(area.get_center().x, 0.0, area.get_center().y)
	_plane = MeshInstance3D.new()
	_plane.name = "Plane"
	_plane.mesh = mesh
	_plane.material_override = _material
	_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_plane)
