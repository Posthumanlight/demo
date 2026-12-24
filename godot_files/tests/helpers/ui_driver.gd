class_name UiDriver
extends RefCounted
## Finds and presses things on screen like a player does (test-only). Use it with OptionsFixture, which hides GUT's own window
## and sets the UI size.


static func buttons(root: Node) -> Array:
	return root.find_children("*", "Button", true, false).filter(
			func(button: Button) -> bool: return button.is_visible_in_tree())


static func button(root: Node, text: String) -> Button:
	for found: Button in buttons(root):
		if found.text == text:
			return found
	return null


## Every text a player can read under `root`, joined with line breaks.
static func text_of(root: Node) -> String:
	var out := PackedStringArray()
	for label: Label in root.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			out.append(label.text)
	return "\n".join(out)


## A real press and release through the viewport.
static func click(viewport: Viewport, at: Vector2, button_index := MOUSE_BUTTON_LEFT) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button_index
		event.pressed = pressed
		event.position = at
		event.global_position = at
		viewport.push_input(event, true)


static func press(button_to_press: Button) -> void:
	click(button_to_press.get_viewport(), button_to_press.get_global_rect().get_center())


static func escape(viewport: Viewport) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	viewport.push_input(event)
