class_name PropLibrary
extends RefCounted
## The small models that decorate the world map, by id (raw_assets/world/build_props.py): 1 unit high, standing on the
## ground around the origin, coloured by their vertices.

const ROOT := "res://assets/world/props/"


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for path in ContentIndex.files(ROOT, ".glb"):
		out.append(StringName(path.get_file().get_basename()))
	return out


## Null for an unknown id.
static func mesh(id: StringName) -> Mesh:
	var path := "%s%s.glb" % [ROOT, id]
	if not ResourceLoader.exists(path):
		return null
	var model: Node = (load(path) as PackedScene).instantiate()
	var parts := model.find_children("*", "MeshInstance3D", true, false)
	var out: Mesh = null if parts.is_empty() else (parts[0] as MeshInstance3D).mesh
	model.free()
	return out
