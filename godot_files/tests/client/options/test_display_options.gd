extends GutTest
## DisplayOptions (docs/ui/display-options.md): applies the choices to the window, saves them, and keeps the UI size
## fitting when the window changes.

var screen: FakeGameWindow
var _window_size: Vector2i


func before_each() -> void:
	_window_size = get_window().size
	OptionsFixture.forget_choices()
	screen = FakeGameWindow.new()


func after_each() -> void:
	get_window().size = _window_size
	get_window().content_scale_factor = 1.0
	OptionsFixture.forget_choices()
	await wait_process_frames(1)


## What a start of the game does.
func _start(is_mobile := false) -> DisplayOptions:
	var options := DisplayOptions.new()
	options.path = OptionsFixture.path
	options.screen = screen
	options.is_mobile = is_mobile
	add_child_autofree(options)
	return options


func test_the_first_start_changes_nothing() -> void:
	_start()
	assert_eq(screen.sizes, [] as Array[Vector2i])
	assert_false(screen.is_fullscreen)
	assert_eq(get_window().content_scale_factor, 1.0)
	assert_false(FileAccess.file_exists(OptionsFixture.path), "nothing is written before a choice")


func test_choices_apply_at_once_and_at_the_next_start() -> void:
	var options := _start()
	options.set_window_size(Vector2i(1280, 720))
	options.set_ui_percent(125)
	assert_eq(screen.sizes, [Vector2i(1280, 720)] as Array[Vector2i])
	assert_eq(get_window().content_scale_factor, 1.25)
	get_window().content_scale_factor = 1.0
	screen = FakeGameWindow.new()
	var next := _start()
	assert_eq(screen.sizes, [Vector2i(1280, 720)] as Array[Vector2i])
	assert_eq(get_window().content_scale_factor, 1.25)
	assert_eq(next.settings.ui_percent, 125)


func test_fullscreen_and_back() -> void:
	var options := _start()
	options.set_window_size(Vector2i(1600, 900))
	options.set_fullscreen(true)
	assert_true(screen.is_fullscreen)
	screen = FakeGameWindow.new()
	options = _start()
	assert_true(screen.is_fullscreen, "kept")
	assert_eq(screen.sizes, [] as Array[Vector2i], "no resize before it")
	options.set_fullscreen(false)
	assert_false(screen.is_fullscreen)
	assert_eq(screen.sizes, [Vector2i(1600, 900)] as Array[Vector2i], "the window it had")


## The player may have dragged the window meanwhile, so the size they pick applies even when it is the saved one.
func test_picking_the_same_size_again_resizes_again() -> void:
	var options := _start()
	options.set_window_size(Vector2i(1280, 720))
	options.set_window_size(Vector2i(1280, 720))
	assert_eq(screen.sizes.size(), 2)


func test_the_ui_size_leaves_the_window_alone() -> void:
	var options := _start()
	options.set_ui_percent(75)
	assert_eq(screen.sizes, [] as Array[Vector2i])
	assert_eq(get_window().content_scale_factor, 0.75)


func test_a_saved_size_too_big_for_this_screen_is_reduced_but_not_forgotten() -> void:
	_start().set_window_size(Vector2i(1600, 900))
	screen = FakeGameWindow.new()
	screen.free = Vector2i(1366, 700)
	var options := _start()
	assert_eq(screen.sizes, [Vector2i(1152, 648)] as Array[Vector2i])
	assert_eq(options.settings.window_size, Vector2i(1600, 900), "the big screen may come back")


func test_the_ui_size_follows_the_window() -> void:
	var options := _start()
	get_window().size = Vector2i(1280, 720)
	options.set_ui_percent(150)
	assert_almost_eq(get_window().content_scale_factor, 1152.0 / UiScale.MIN_CANVAS_WIDTH, 0.001, "16:9")
	assert_true(options.is_ui_limited())
	assert_eq(options.largest_ui_percent(), 140)
	get_window().size = Vector2i(1560, 720)
	await wait_process_frames(1)
	assert_almost_eq(get_window().content_scale_factor, 1.5, 0.001, "19.5:9 has the room")
	assert_false(options.is_ui_limited())
	get_window().size = Vector2i(1280, 720)
	await wait_process_frames(1)
	assert_almost_eq(get_window().content_scale_factor, 1152.0 / UiScale.MIN_CANVAS_WIDTH, 0.001, "and back")


func test_auto_is_never_called_limited() -> void:
	var options := _start()
	assert_eq(options.settings.ui_percent, UiScale.AUTO)
	assert_false(options.is_ui_limited())


func test_a_phone_keeps_its_window() -> void:
	var file := ConfigFile.new()
	file.set_value(DisplaySettings.SECTION, "fullscreen", true)
	file.set_value(DisplaySettings.SECTION, "window_size", Vector2i(1600, 900))
	file.save(OptionsFixture.path)
	var options := _start(true)
	options.set_window_size(Vector2i(1280, 720))
	assert_false(screen.is_fullscreen)
	assert_eq(screen.sizes, [] as Array[Vector2i])


func test_other_settings_in_the_file_are_kept() -> void:
	var file := ConfigFile.new()
	file.set_value("audio", "volume", 7)
	file.save(OptionsFixture.path)
	_start().set_ui_percent(100)
	file = ConfigFile.new()
	file.load(OptionsFixture.path)
	assert_eq(file.get_value("audio", "volume"), 7)
	assert_eq(file.get_value(DisplaySettings.SECTION, "ui_percent"), 100)


func test_a_broken_file_starts_with_the_defaults_and_can_be_replaced() -> void:
	FileAccess.open(OptionsFixture.path, FileAccess.WRITE).store_string("[display\nui_percent=125\n]]=")
	var options := _start()
	assert_engine_error("ConfigFile parse error")
	assert_eq(options.settings.ui_percent, UiScale.AUTO)
	options.set_ui_percent(75)
	assert_engine_error("ConfigFile parse error", "read once more, then replaced")
	assert_eq(_start().settings.ui_percent, 75)


func test_every_choice_is_announced() -> void:
	var options := _start()
	watch_signals(options)
	options.set_ui_percent(100)
	options.set_window_size(Vector2i(1280, 720))
	options.set_fullscreen(true)
	assert_signal_emit_count(options, "changed", 3)


func test_there_is_one_for_the_whole_game() -> void:
	var options := DisplayOptions.new()
	options.path = OptionsFixture.path
	options.screen = screen
	options.name = DisplayOptions.NODE_NAME
	get_tree().root.add_child(options)
	assert_same(DisplayOptions.in_tree(get_tree()), options)
	options.free()
