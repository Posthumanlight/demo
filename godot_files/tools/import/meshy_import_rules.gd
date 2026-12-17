class_name MeshyImportRules
extends RefCounted
## What the unit-model import does to every Meshy .glb (docs/art/unit-models.md). Kept apart from the
## editor-only post-import script so tests can run it. Editor/import-time only (tools/ is not exported).

## Clips whose name starts with one of these loop; everything else plays once.
const LOOP_PREFIXES: Array[String] = ["Idle", "Walk", "Running", "Run", "Casual_Walk"]


static func should_loop(clip_name: String) -> bool:
	for prefix in LOOP_PREFIXES:
		if clip_name.begins_with(prefix):
			return true
	return false


## Sets every clip's loop mode by name and makes every material single-sided (Meshy exports everything
## double-sided, which doubles fragment work on mobile GPUs).
static func apply(root: Node) -> void:
	for node in root.find_children("*", "AnimationPlayer", true, false):
		var player := node as AnimationPlayer
		for library_name in player.get_animation_library_list():
			var library := player.get_animation_library(library_name)
			for clip in library.get_animation_list():
				library.get_animation(clip).loop_mode = \
					Animation.LOOP_LINEAR if should_loop(String(clip)) else Animation.LOOP_NONE
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for surface in mesh_instance.mesh.get_surface_count():
			var material := mesh_instance.mesh.surface_get_material(surface) as BaseMaterial3D
			if material != null:
				material.cull_mode = BaseMaterial3D.CULL_BACK
