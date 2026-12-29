extends GutTest
## Choosing an amount by finger (docs/ui/match-screen.md §5).

var _fixture: OptionsFixture
var _picker: AmountPicker


func before_each() -> void:
	_fixture = OptionsFixture.new()
	_fixture.install(get_tree())
	_picker = add_child_autofree(AmountPicker.new())
	_picker.setup(10)
	await wait_process_frames(2)


func after_each() -> void:
	_fixture.restore()
	await wait_process_frames(1)


func _press(text: String) -> int:
	UiDriver.press(UiDriver.button(_picker, text))
	await wait_process_frames(1)
	return _picker.value


func test_buttons_and_slider() -> void:
	watch_signals(_picker)
	assert_eq(_picker.value, 0)
	assert_eq(await _press("+"), 1)
	assert_signal_emitted_with_parameters(_picker, "changed", [1])
	assert_eq(await _press("Max"), 10)
	assert_eq(await _press("-"), 9)
	var slider: HSlider = _picker.find_children("*", "HSlider", true, false)[0]
	slider.value = 4
	assert_eq(_picker.value, 4)
	assert_string_contains(UiDriver.text_of(_picker), "4")


func test_picker_stays_in_range() -> void:
	assert_eq(await _press("-"), 0)
	await _press("Max")
	assert_eq(await _press("+"), 10)
	_picker.value = 99
	assert_eq(_picker.value, 10)
	_picker.setup(6)
	assert_eq(_picker.value, 6, "a smaller maximum pulls it down")
	_picker.setup(8)
	assert_eq(_picker.value, 6)


func test_nothing_to_choose() -> void:
	_picker.setup(0)
	for text: String in ["-", "+", "Max"]:
		assert_true(UiDriver.button(_picker, text).disabled, text)
	_picker.setup(1)
	assert_false(UiDriver.button(_picker, "+").disabled)


func test_fingers_can_hit_it() -> void:
	for part: Control in UiDriver.buttons(_picker) + _picker.find_children("*", "HSlider", true, false):
		assert_gte(part.size.y, 52.0, part.get_class())


## Windows have the colour of plain buttons, so what one can press there is darker.
func test_buttons_stand_out_from_a_window() -> void:
	for button in UiDriver.buttons(_picker):
		var fill := (button.get_theme_stylebox(&"normal") as StyleBoxFlat).bg_color
		assert_gt(absf(fill.get_luminance() - ModalPanel.PANEL_COLOR.get_luminance()), 0.04, button.text)
