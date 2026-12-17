@tool
extends EditorScenePostImport
## Post-import script for unit models (set as `import_script/path` in every unit .glb's .import; the visual
## data test checks it). The rules themselves live in MeshyImportRules.


func _post_import(scene: Node) -> Object:
	MeshyImportRules.apply(scene)
	return scene
