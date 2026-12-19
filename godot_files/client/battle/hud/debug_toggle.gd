class_name DebugToggle
extends Button
## "Debug": the always-visible switch of the debug UI (DebugUi), a toggle button that shows its state (pressed =
## debug shown) plus the F3 key. It hides nothing itself: the HUD reacts to `toggled_debug`.

signal toggled_debug(on: bool)

const HEIGHT := 52


func _init() -> void:
	text = "Debug"
	toggle_mode = true
	button_pressed = true
	custom_minimum_size = Vector2(0, HEIGHT)
	toggled.connect(func(on: bool) -> void: toggled_debug.emit(on))


func _ready() -> void:
	DebugUi.ensure_action()


func is_debug_shown() -> bool:
	return button_pressed


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(DebugUi.ACTION) and not event.is_echo():
		button_pressed = not button_pressed
		get_viewport().set_input_as_handled()
