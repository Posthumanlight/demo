class_name FakeModel
extends RefCounted
## A stand-in for an imported unit model (test-only): a Node3D root with a 2.0-tall box mesh (feet at y 0) and
## an AnimationPlayer whose clips are empty Animations of the given lengths.

const HEIGHT := 2.0


## `clips`: clip name -> length in seconds. Names listed in `looping` loop.
static func build(clips: Dictionary, looping: Array = []) -> PackedScene:
	var root := Node3D.new()
	root.name = "FakeModel"
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Body"
	var box := BoxMesh.new()
	box.size = Vector3(0.6, HEIGHT, 0.4)
	mesh_instance.mesh = box
	mesh_instance.position = Vector3(0.0, HEIGHT * 0.5, 0.0)
	root.add_child(mesh_instance)
	mesh_instance.owner = root
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	var library := AnimationLibrary.new()
	for clip: String in clips:
		var animation := Animation.new()
		animation.length = clips[clip]
		animation.loop_mode = Animation.LOOP_LINEAR if looping.has(clip) else Animation.LOOP_NONE
		library.add_animation(clip, animation)
	player.add_animation_library(&"", library)
	root.add_child(player)
	player.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	root.free()
	return scene


static func player_of(node: Node) -> AnimationPlayer:
	var found := node.find_children("*", "AnimationPlayer", true, false)
	return null if found.is_empty() else found[0]
