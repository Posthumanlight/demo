extends GutTest
## The saved display choices (docs/ui/display-options.md): what they start as, saving and loading, bad files, and which
## window sizes a screen has room for.


func _round_trip(settings: DisplaySettings) -> DisplaySettings:
	var file := ConfigFile.new()
	settings.write_to(file)
	var parsed := ConfigFile.new()
	assert_eq(parsed.parse(file.encode_to_text()), OK)
	return DisplaySettings.read_from(parsed)


func _assert_defaults(settings: DisplaySettings, why: String) -> void:
	assert_false(settings.fullscreen, why)
	assert_eq(settings.window_size, DisplaySettings.DEFAULT_WINDOW_SIZE, why)
	assert_eq(settings.ui_percent, UiScale.AUTO, why)


func test_starts_as_the_game_did_before_it_had_options() -> void:
	_assert_defaults(DisplaySettings.new(), "new")
	_assert_defaults(DisplaySettings.read_from(ConfigFile.new()), "an empty file")
	assert_eq(DisplaySettings.DEFAULT_WINDOW_SIZE, Vector2i(
			ProjectSettings.get_setting("display/window/size/viewport_width"),
			ProjectSettings.get_setting("display/window/size/viewport_height")), "the project's own window")


func test_choices_survive_saving() -> void:
	var settings := DisplaySettings.new()
	settings.fullscreen = true
	settings.window_size = Vector2i(1600, 900)
	settings.ui_percent = 125
	var loaded := _round_trip(settings)
	assert_true(loaded.fullscreen)
	assert_eq(loaded.window_size, Vector2i(1600, 900))
	assert_eq(loaded.ui_percent, 125)


func test_bad_values_become_the_defaults() -> void:
	var file := ConfigFile.new()
	file.set_value(DisplaySettings.SECTION, "fullscreen", "yes")
	file.set_value(DisplaySettings.SECTION, "window_size", Vector2i(7, 100000))
	file.set_value(DisplaySettings.SECTION, "ui_percent", 9000)
	_assert_defaults(DisplaySettings.read_from(file), "unknown values")
	file.set_value(DisplaySettings.SECTION, "window_size", [1, 2])
	file.set_value(DisplaySettings.SECTION, "ui_percent", "big")
	_assert_defaults(DisplaySettings.read_from(file), "wrong types")


## One bad value does not lose the others.
func test_good_values_are_kept_beside_a_bad_one() -> void:
	var file := ConfigFile.new()
	file.set_value(DisplaySettings.SECTION, "window_size", null)
	file.set_value(DisplaySettings.SECTION, "ui_percent", 75)
	assert_eq(DisplaySettings.read_from(file).ui_percent, 75)


func test_only_sizes_the_screen_has_room_for_are_offered() -> void:
	assert_eq(DisplaySettings.window_sizes(Vector2i(1920, 1032)),
			[Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1600, 900)] as Array[Vector2i], "a 1080p screen's free area")
	assert_eq(DisplaySettings.window_sizes(Vector2i(10000, 10000)), DisplaySettings.WINDOW_SIZES, "all of them")
	assert_eq(DisplaySettings.window_sizes(Vector2i(800, 600)), [Vector2i(1152, 648)] as Array[Vector2i],
			"never an empty list")


func test_a_size_that_no_longer_fits_becomes_the_largest_that_does() -> void:
	var room := Vector2i(1920, 1032)
	assert_eq(DisplaySettings.fitting(Vector2i(3840, 2160), room), Vector2i(1600, 900))
	assert_eq(DisplaySettings.fitting(Vector2i(1280, 720), room), Vector2i(1280, 720))
	assert_eq(DisplaySettings.fitting(Vector2i(1280, 720), Vector2i(800, 600)), Vector2i(1152, 648))
