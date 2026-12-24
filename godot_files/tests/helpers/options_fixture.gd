class_name OptionsFixture
extends RefCounted
## Display options for tests: their own settings file and a FakeGameWindow instead of the real one. Call `restore` in
## after_each: the UI size belongs to the root window, which all tests share. Meanwhile GUT's own output window is hidden:
## it lies above everything, so it would take the clicks meant for the panel.

const GUT_LAYER := ^"GutRunner/GutLayer"

## Its own per process, so that test runs side by side don't share it.
static var path := "user://test_settings_%d.cfg" % OS.get_process_id()

var options: DisplayOptions
var screen := FakeGameWindow.new()
var _window: Window
var _window_size: Vector2i


## Under the root window, where every scene of the game finds them (DisplayOptions.in_tree).
func install(tree: SceneTree, is_mobile := false) -> void:
	_window = tree.root
	_window_size = _window.size
	_show_gut(false)
	forget_choices()
	options = DisplayOptions.new()
	options.name = DisplayOptions.NODE_NAME
	options.path = path
	options.screen = screen
	options.is_mobile = is_mobile
	tree.root.add_child(options)


func restore() -> void:
	_window.size = _window_size
	options.free()
	_window.content_scale_factor = 1.0
	_show_gut(true)
	forget_choices()


func _show_gut(on: bool) -> void:
	var layer := _window.get_node_or_null(GUT_LAYER) as CanvasLayer
	if layer != null:
		layer.visible = on


static func forget_choices() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
