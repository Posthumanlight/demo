class_name DebugUi
extends RefCounted
## The debug UI's group (docs/design/combat-ui.md §3): developer widgets (hints, seeds, map generator, demo army
## editor, ZoC / Zones toggles) are marked, and one call shows or hides them all. Real combat UI is never marked.
## Widgets are marked through the owner of the on/off state (SandboxHud.mark_debug), which also hides one marked
## while debug is hidden and re-applies the state after a rebuild.

const GROUP := &"debug_ui"
## F3 toggles the debug UI. Registered at runtime when missing, like CameraInputActions.
const ACTION := &"toggle_debug_ui"


## Puts `node` (a Control) in the debug group.
static func mark(node: Node) -> void:
	node.add_to_group(GROUP)


## Shows or hides every marked Control that is in `tree`.
static func set_visible(tree: SceneTree, on: bool) -> void:
	for node in tree.get_nodes_in_group(GROUP):
		var control := node as Control
		if control != null:
			control.visible = on


## Adds the F3 action when the project doesn't define it. Safe to call any number of times.
static func ensure_action() -> void:
	if InputMap.has_action(ACTION):
		return
	InputMap.add_action(ACTION)
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F3
	InputMap.action_add_event(ACTION, event)
