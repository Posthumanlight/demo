extends Node
## Boot entry point. Routes to the first playable scene.

const FIRST_SCENE := "res://client/battle/battle_sandbox.tscn"


func _ready() -> void:
	# Deferred: changing scene during _ready of the current scene is not allowed.
	get_tree().change_scene_to_file.call_deferred(FIRST_SCENE)
