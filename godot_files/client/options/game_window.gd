class_name GameWindow
extends RefCounted
## The operating system's side of the game window: how much room its screen has, its size and fullscreen. The one place
## that moves the window; tests put their own in its place (DisplayOptions.screen).


## The largest content the window can have on its screen, with its frame and beside the taskbar.
func room(window: Window) -> Vector2i:
	return _free_area(window).size


## An ordinary window with a frame, in the middle of its screen: `size`, or the largest offered one that fits. The room is
## measured after the change of mode, because a fullscreen window has no frame.
func show_windowed(window: Window, size: Vector2i) -> void:
	window.mode = Window.MODE_WINDOWED
	window.size = DisplaySettings.fitting(size, room(window))
	var area := _free_area(window)
	window.position = area.position + (area.size - window.size) / 2


## Exclusive: the plain fullscreen mode leaves a line of pixels free. Neither changes the monitor's resolution.
func show_fullscreen(window: Window) -> void:
	window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN


## Where the window's content can be without its frame leaving the usable part of the screen.
static func _free_area(window: Window) -> Rect2i:
	var usable := DisplayServer.screen_get_usable_rect(window.current_screen)
	var frame := window.get_size_with_decorations() - window.size
	var corner := window.position - window.get_position_with_decorations()
	return Rect2i(usable.position + corner, usable.size - frame)
