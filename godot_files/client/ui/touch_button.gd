class_name TouchButton
extends RefCounted
## The one way to make a button of the game's UI: at least HudColumn.TOUCH_HEIGHT in both directions, so a finger hits it.

## Fill of solid buttons, and of the one that matters most on a screen.
const PLAIN := Color(0.2, 0.22, 0.26)
const ACCENT := Color(0.13, 0.4, 0.68)
## Fill of solid buttons in a window (ModalPanel), which itself is as light as PLAIN.
const IN_WINDOW := Color(0.1, 0.11, 0.135)
const PADDING := 6


## `parent` (optional): what it is added to.
static func make(text: String, pressed: Callable, parent: Node = null) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(HudColumn.TOUCH_HEIGHT, HudColumn.TOUCH_HEIGHT)
	button.pressed.connect(pressed)
	if parent != null:
		parent.add_child(button)
	return button


## Gives a button a fill of its own, so that it stands out from the dark panel it lies on. Returns the button.
static func solid(button: Button, color := PLAIN) -> Button:
	var fills: Dictionary[StringName, Color] = {&"normal": color, &"hover": color.lightened(0.12), &"pressed": color.darkened(0.25),
			&"hover_pressed": color.darkened(0.25), &"disabled": Color(PLAIN, 0.45)}
	for state in fills:
		button.add_theme_stylebox_override(state, HudColumn.flat_box(fills[state], PADDING))
	return button
