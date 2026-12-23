class_name DecorView
extends Node3D
## Draws what DecorScatter placed: one MultiMesh per prop and chunk of tiles, all with one material.

const MATERIAL := preload("res://client/adventure/world/decor/world_props.tres")
## Lower props cast no shadow: nobody would miss it.
const SHADOW_HEIGHT := 0.6


## `size`: the map's, in tiles.
func build(scatter: DecorScatter, size: Vector2i) -> void:
	NodeChildren.clear(self)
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


func _add(prop: StringName, mesh: Mesh, places: Array[Transform3D]) -> void:
	var is_tall := places.any(func(place: Transform3D) -> bool: return place.basis.y.length() >= SHADOW_HEIGHT)
	var part := MapTokenMeshes.layer(prop, mesh, places, is_tall)
	part.material_override = MATERIAL
	part.set_meta(&"prop", prop)
	add_child(part)
