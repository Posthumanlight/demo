class_name DecorView
extends Node3D
## Draws what DecorScatter placed: one MultiMesh per prop and chunk of tiles, all with one material.

const MATERIAL := preload("res://client/adventure/world/decor/world_props.tres")
## Lower props cast no shadow: nobody would miss it.
const SHADOW_HEIGHT := 0.6


## `size`: the map's, in tiles.
func build(scatter: DecorScatter, size: Vector2i) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var meshes: Dictionary[StringName, Mesh] = {}
	for y in range(0, size.y, TerrainView.CHUNK):
		for x in range(0, size.x, TerrainView.CHUNK):
			var chunk := Rect2i(x, y, TerrainView.CHUNK, TerrainView.CHUNK).intersection(Rect2i(Vector2i.ZERO, size))
			var placed := scatter.place(chunk)
			for prop in placed:
				if not meshes.has(prop):
					meshes[prop] = PropLibrary.mesh(prop)
				if meshes[prop] != null:
					_add(prop, meshes[prop], placed[prop])


func _add(prop: StringName, mesh: Mesh, places: Array) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = places.size()
	var tallest := 0.0
	for i in places.size():
		multimesh.set_instance_transform(i, places[i])
		tallest = maxf(tallest, places[i].basis.y.length())
	var part := MultiMeshInstance3D.new()
	part.multimesh = multimesh
	part.material_override = MATERIAL
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tallest >= SHADOW_HEIGHT \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.set_meta(&"prop", prop)
	add_child(part)
