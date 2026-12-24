class_name TouchButton
extends RefCounted
## The one way to make a button of the game's UI: at least HudColumn.TOUCH_HEIGHT in both directions, so a finger hits it.


## `parent` (optional): what it is added to.
static func make(text: String, pressed: Callable, parent: Node = null) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(HudColumn.TOUCH_HEIGHT, HudColumn.TOUCH_HEIGHT)
	button.pressed.connect(pressed)
	if parent != null:
		parent.add_child(button)
	return button
