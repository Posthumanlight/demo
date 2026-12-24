extends Node
## Boot entry point. Applies the player's display options, then routes to the first playable scene.

const FIRST_SCENE := "res://client/battle/battle_sandbox.tscn"


func _ready() -> void:
	# Deferred: neither adding a node to the root nor changing the scene is allowed during _ready of the current scene.
	_start.call_deferred()


func _start() -> void:
	DisplayOptions.in_tree(get_tree())
	get_tree().change_scene_to_file(FIRST_SCENE)
