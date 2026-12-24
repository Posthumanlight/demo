class_name FakeGameWindow
extends GameWindow
## Stands in for the operating system's window (headless there is none): a screen with room for `free` pixels, and a
## record of what the window was asked to be.

var free := Vector2i(1920, 1032)
var is_fullscreen := false
## Every size it took, in order.
var sizes: Array[Vector2i] = []


func room(_window: Window) -> Vector2i:
	return free


func show_windowed(_window: Window, size: Vector2i) -> void:
	is_fullscreen = false
	sizes.append(DisplaySettings.fitting(size, free))


func show_fullscreen(_window: Window) -> void:
	is_fullscreen = true
