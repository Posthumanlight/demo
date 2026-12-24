class_name DisplaySettings
extends RefCounted
## The player's display choices (docs/ui/display-options.md) as plain values, how they are written to a settings file,
## and which window sizes a screen has room for. DisplayOptions applies them.

const SECTION := "display"
## The project's own window (project settings), so a player who never opens the options sees no change.
const DEFAULT_WINDOW_SIZE := Vector2i(1152, 648)
## Smallest first.
const WINDOW_SIZES: Array[Vector2i] = [
	DEFAULT_WINDOW_SIZE, Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]

var fullscreen := false
## One of WINDOW_SIZES; what the window has when it is not fullscreen.
var window_size := DEFAULT_WINDOW_SIZE
## UiScale.AUTO or one of UiScale.SIZES.
var ui_percent := UiScale.AUTO


func write_to(file: ConfigFile) -> void:
	file.set_value(SECTION, "fullscreen", fullscreen)
	file.set_value(SECTION, "window_size", window_size)
	file.set_value(SECTION, "ui_percent", ui_percent)


## Anything missing or not on offer (an older or edited file) is the default.
static func read_from(file: ConfigFile) -> DisplaySettings:
	var out := new()
	var saved_fullscreen: Variant = file.get_value(SECTION, "fullscreen", false)
	if saved_fullscreen is bool:
		out.fullscreen = saved_fullscreen
	var saved_size: Variant = file.get_value(SECTION, "window_size", DEFAULT_WINDOW_SIZE)
	if saved_size is Vector2i and WINDOW_SIZES.has(saved_size):
		out.window_size = saved_size
	var saved_percent: Variant = file.get_value(SECTION, "ui_percent", UiScale.AUTO)
	if saved_percent is int and UiScale.choices(false).has(saved_percent):
		out.ui_percent = saved_percent
	return out


## The sizes that fit into `room` (a screen's free area without the window's frame); at least the smallest.
static func window_sizes(room: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for size in WINDOW_SIZES:
		if out.is_empty() or (size.x <= room.x and size.y <= room.y):
			out.append(size)
	return out


## `size` where it fits, else the largest that does (a saved size on a smaller screen).
static func fitting(size: Vector2i, room: Vector2i) -> Vector2i:
	var sizes := window_sizes(room)
	return size if sizes.has(size) else sizes[-1]
