extends GutTest
## Panels over a dimmed screen: options, questions, windows on the adventure map (docs/ui/match-screen.md §4).


## Notes every tap and wheel turn that reaches the game behind the panel.
class Behind:
	extends Node
	var events := 0

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			events += 1


var _fixture: OptionsFixture
var _behind: Behind


func before_each() -> void:
	_fixture = OptionsFixture.new()
	_fixture.install(get_tree())
	_behind = Behind.new()
	add_child_autofree(_behind)


func after_each() -> void:
	_fixture.restore()
	await wait_process_frames(1)


func _open(title := "Title") -> ModalPanel:
	var panel := ModalPanel.new()
	panel.title = title
	add_child_autofree(panel)
	await wait_process_frames(2)
	return panel


func test_shows_its_title_and_a_close_button() -> void:
	var panel := await _open("Market")
	assert_string_contains(UiDriver.text_of(panel), "Market")
	watch_signals(panel)
	UiDriver.press(UiDriver.button(panel, "Close"))
	await wait_process_frames(2)
	assert_false(is_instance_valid(panel))


func test_closing_is_reported_once() -> void:
	var panel := await _open()
	var closed: Array[int] = [0]
	panel.closed.connect(func() -> void: closed[0] += 1)
	UiDriver.escape(get_viewport())
	UiDriver.escape(get_viewport())
	await wait_process_frames(2)
	assert_eq(closed, [1] as Array[int])


func test_taps_and_wheel_stay_in_the_window() -> void:
	await _open()
	for at: Vector2 in [Vector2(20, 20), get_viewport().get_visible_rect().get_center()]:
		UiDriver.click(get_viewport(), at)
		UiDriver.click(get_viewport(), at, MOUSE_BUTTON_WHEEL_UP)
	assert_eq(_behind.events, 0)


func test_asking() -> void:
	for expected: Array in [["Leave", 1], ["Cancel", 0]]:
		var panel := ModalPanel.ask(self, "Leave the match?", "Leave")
		await wait_process_frames(2)
		var confirmed: Array[int] = [0]
		panel.confirmed.connect(func() -> void: confirmed[0] += 1)
		assert_string_contains(UiDriver.text_of(panel), "Leave the match?")
		UiDriver.press(UiDriver.button(panel, expected[0]))
		await wait_process_frames(2)
		assert_eq(confirmed[0], expected[1], expected[0])
		assert_false(is_instance_valid(panel), "closed either way")


func test_solid_buttons_stand_out_from_a_panel() -> void:
	var button: Button = autofree(TouchButton.solid(TouchButton.make("Go", func() -> void: pass), TouchButton.ACCENT))
	assert_eq((button.get_theme_stylebox("normal") as StyleBoxFlat).bg_color, TouchButton.ACCENT)
	assert_ne((button.get_theme_stylebox("disabled") as StyleBoxFlat).bg_color, TouchButton.ACCENT, "one sees that it is off")


func test_touch_buttons() -> void:
	var pressed: Array[int] = [0]
	var row: HBoxContainer = add_child_autofree(HBoxContainer.new())
	var button := TouchButton.make("+", func() -> void: pressed[0] += 1, row)
	await wait_process_frames(1)
	assert_eq(button.get_parent(), row)
	assert_gte(button.size.x, 52.0)
	assert_gte(button.size.y, 52.0)
	button.pressed.emit()
	assert_eq(pressed[0], 1)
