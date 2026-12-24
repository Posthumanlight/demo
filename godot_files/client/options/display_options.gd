class_name DisplayOptions
extends Node
## Keeps the window and the UI as large as the player chose (docs/ui/display-options.md), from the start of the game
## (Main) to its end: it lives under the root window, so a change of scene does not touch it. Not an autoload, because the
## tests and the capture tools must not start with the player's choices.

## A choice was made (and applied, and saved).
signal changed

const NODE_NAME := "DisplayOptions"

## The settings file. Other parts of the game may keep their own sections in it.
var path := "user://settings.cfg"
## The choices as saved. Change them with the setters below.
var settings := DisplaySettings.new()
## A phone's game always fills the screen, so only the UI size counts there.
var is_mobile := OS.has_feature("mobile")
var screen := GameWindow.new()

var _window: Window


## The game's display options; the first call creates them, which applies the saved choices.
static func in_tree(tree: SceneTree) -> DisplayOptions:
	var found := tree.root.get_node_or_null(NODE_NAME) as DisplayOptions
	if found == null:
		found = new()
		found.name = NODE_NAME
		tree.root.add_child(found)
	return found


func _ready() -> void:
	_window = get_window()
	settings = DisplaySettings.read_from(_read_file())
	# The window already is what the project settings say: a player without choices sees no jump.
	if settings.fullscreen or settings.window_size != DisplaySettings.DEFAULT_WINDOW_SIZE:
		_show_window()
	_window.size_changed.connect(_fit_ui)
	_fit_ui()


func set_fullscreen(on: bool) -> void:
	settings.fullscreen = on
	_show_window()
	_chosen()


## One of window_sizes().
func set_window_size(size: Vector2i) -> void:
	settings.window_size = size
	_show_window()
	_chosen()


## UiScale.AUTO or one of UiScale.SIZES.
func set_ui_percent(percent: int) -> void:
	settings.ui_percent = percent
	_fit_ui()
	_chosen()


## What this screen has room for.
func window_sizes() -> Array[Vector2i]:
	return DisplaySettings.window_sizes(screen.room(_window))


## Whether the chosen UI size is larger than this window can hold, so that a smaller one is shown.
func is_ui_limited() -> bool:
	return settings.ui_percent / 100.0 > _ui_limit()


## The largest UI size this window can hold.
func largest_ui_percent() -> int:
	return floori(_ui_limit() * 100.0)


func _ui_limit() -> float:
	return UiScale.limit(_window.size, _window.content_scale_size)


func _show_window() -> void:
	if is_mobile:
		return
	if settings.fullscreen:
		screen.show_fullscreen(_window)
	else:
		screen.show_windowed(_window, settings.window_size)


## Also after every change of the window's size. Setting the factor reports a new size once more, hence the check.
func _fit_ui() -> void:
	var factor := UiScale.factor(settings.ui_percent, _window.size, _window.content_scale_size,
			DisplayServer.screen_get_dpi(_window.current_screen), is_mobile)
	if not is_equal_approx(factor, _window.content_scale_factor):
		_window.content_scale_factor = factor


func _chosen() -> void:
	var file := _read_file()
	settings.write_to(file)
	var error := file.save(path)
	if error != OK:
		push_warning("Can't save the display options to %s: %s" % [path, error_string(error)])
	changed.emit()


## Empty when there is no file yet or it can't be read.
func _read_file() -> ConfigFile:
	var file := ConfigFile.new()
	if FileAccess.file_exists(path) and file.load(path) != OK:
		file.clear()
	return file
