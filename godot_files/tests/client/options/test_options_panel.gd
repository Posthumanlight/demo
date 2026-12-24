extends GutTest
## The options panel (docs/ui/display-options.md): what it offers, that a press is applied at once, and that it fits the
## smallest canvas with buttons a finger can hit.

var fixture: OptionsFixture
var panel: OptionsPanel


func before_each() -> void:
	fixture = OptionsFixture.new()


func after_each() -> void:
	if is_instance_valid(panel):
		panel.free()
	fixture.restore()
	await wait_process_frames(1)


func _open(is_mobile := false) -> void:
	fixture.install(get_tree(), is_mobile)
	panel = OptionsPanel.open_over(self)
	await wait_process_frames(2)


func _buttons() -> Array:
	return panel.find_children("*", "Button", true, false)


func _texts() -> Array:
	return _buttons().map(func(button: Button) -> String: return button.text)


func _button(text: String) -> Button:
	for button: Button in _buttons():
		if button.text == text:
			return button
	fail_test("no button '%s' in %s" % [text, _texts()])
	return null


## A real click, through the viewport.
func _click(text: String) -> void:
	var at := _button(text).get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		get_viewport().push_input(event, true)
	await wait_process_frames(2)


func test_offers_what_the_screen_has_room_for() -> void:
	await _open()
	assert_eq(_texts(), ["Windowed", "Fullscreen", "1152×648", "1280×720", "1600×900", "Auto", "75%", "100%", "125%",
			"150%", "Close"])


func test_shows_the_choices_in_force() -> void:
	await _open()
	for text: String in ["Windowed", "1152×648", "Auto"]:
		assert_true(_button(text).button_pressed, text)
	for text: String in ["Fullscreen", "1280×720", "100%"]:
		assert_false(_button(text).button_pressed, text)


func test_a_press_applies_at_once() -> void:
	await _open()
	await _click("1280×720")
	assert_eq(fixture.screen.sizes, [Vector2i(1280, 720)] as Array[Vector2i])
	assert_true(_button("1280×720").button_pressed)
	assert_false(_button("1152×648").button_pressed)
	await _click("125%")
	assert_eq(get_window().content_scale_factor, 1.25)
	await _click("75%")
	assert_eq(get_window().content_scale_factor, 0.75, "the panel moved with the UI and still works")
	assert_true(_button("75%").button_pressed)
	assert_false(_button("125%").button_pressed)


func test_window_sizes_wait_while_fullscreen() -> void:
	await _open()
	await _click("Fullscreen")
	assert_true(fixture.screen.is_fullscreen)
	assert_true(_button("1280×720").disabled)
	await _click("Windowed")
	assert_false(fixture.screen.is_fullscreen)
	assert_false(_button("1280×720").disabled)


func test_a_saved_size_too_big_for_the_screen_shows_the_one_in_use() -> void:
	fixture.install(get_tree())
	fixture.options.settings.window_size = Vector2i(3840, 2160)
	panel = OptionsPanel.open_over(self)
	assert_true(_button("1600×900").button_pressed)


func test_says_when_the_window_is_too_small_for_the_ui_size() -> void:
	await _open()
	get_window().size = Vector2i(1280, 720)
	await _click("125%")
	assert_false(panel.limit_label().visible)
	await _click("150%")
	assert_true(panel.limit_label().visible)
	assert_eq(panel.limit_label().text, "This window fits up to 140%.")
	get_window().size = Vector2i(1560, 720)
	await wait_process_frames(2)
	assert_false(panel.limit_label().visible, "a wider window has the room")


func test_a_phone_is_offered_only_ui_sizes() -> void:
	await _open(true)
	assert_eq(_texts(), ["Auto", "100%", "125%", "150%", "Close"])


## All six window sizes on the narrowest canvas there is, and on a phone at its largest.
func test_fits_the_smallest_canvas() -> void:
	fixture.screen.free = Vector2i(10000, 10000)
	await _open()
	fixture.options.set_ui_percent(150)
	for window: Vector2i in [Vector2i(1280, 720), Vector2i(1560, 720)]:
		get_window().size = window
		await wait_process_frames(3)
		var visible := get_viewport().get_visible_rect().grow(-HudColumn.MARGIN)
		var frame := panel.frame().get_global_rect()
		assert_true(visible.encloses(frame), "%s in %s" % [frame, visible])
		for button: Button in _buttons():
			assert_true(frame.encloses(button.get_global_rect()), button.text)


func test_buttons_are_touch_sized() -> void:
	await _open()
	for button: Button in _buttons():
		assert_gte(button.size.x, 52.0, button.text)
		assert_gte(button.size.y, 52.0, button.text)


func test_close_and_escape_close_it() -> void:
	await _open()
	await _click("Close")
	assert_false(is_instance_valid(panel))
	panel = OptionsPanel.open_over(self)
	await wait_process_frames(1)
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	get_viewport().push_input(event)
	await wait_process_frames(2)
	assert_false(is_instance_valid(panel))
